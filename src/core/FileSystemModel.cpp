#include "FileSystemModel.h"

#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileDevice>
#include <QFileInfo>
#include <QHash>
#include <QMimeDatabase>
#include <QMetaObject>
#include <QtConcurrent>

#include <utility>

FileSystemModel::FileSystemModel(QObject *parent)
    : QAbstractListModel(parent)
{
}

int FileSystemModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_visible.size();
}

QVariant FileSystemModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_visible.size())
        return {};

    const FileEntry &entry = m_entries.at(m_visible.at(index.row()));

    switch (role) {
    case NameRole:
        return entry.name;
    case PathRole:
        return entry.path;
    case SizeRole:
        return entry.size;
    case ModifiedRole:
        return entry.modified;
    case IsDirRole:
        return entry.isDir;
    case IsSymlinkRole:
        return entry.isSymlink;
    case PermissionsRole:
        return entry.permissions;
    case MimeTypeRole:
        return entry.mimeType;
    case IconNameRole:
        return entry.iconName;
    default:
        return {};
    }
}

QHash<int, QByteArray> FileSystemModel::roleNames() const
{
    return {
        { NameRole, "name" },
        { PathRole, "path" },
        { SizeRole, "size" },
        { ModifiedRole, "modified" },
        { IsDirRole, "isDir" },
        { IsSymlinkRole, "isSymlink" },
        { PermissionsRole, "permissions" },
        { MimeTypeRole, "mimeType" },
        { IconNameRole, "iconName" },
    };
}

void FileSystemModel::setPath(const QString &path)
{
    const QString cleaned = QDir::cleanPath(path.isEmpty() ? QStringLiteral("/") : path);
    if (m_path == cleaned)
        return;
    m_path = cleaned;
    emit pathChanged();
    scheduleLoad(m_path);
}

void FileSystemModel::reload()
{
    if (!m_path.isEmpty())
        scheduleLoad(m_path);
}

void FileSystemModel::goUp()
{
    if (!canGoUp())
        return;
    QDir dir(m_path);
    dir.cdUp();
    setPath(dir.path());
}

void FileSystemModel::setFilter(const QString &filter)
{
    if (m_filter == filter)
        return;
    m_filter = filter;
    rebuildVisible();
    emit filterChanged();
}

void FileSystemModel::rebuildVisible()
{
    m_visible.clear();
    m_visible.reserve(m_entries.size());
    for (int i = 0; i < m_entries.size(); ++i) {
        if (m_filter.isEmpty() || m_entries.at(i).name.contains(m_filter, Qt::CaseInsensitive))
            m_visible.append(i);
    }
    beginResetModel();
    endResetModel();
    emit countChanged();
}

bool FileSystemModel::canGoUp() const
{
    return QDir::cleanPath(m_path) != QStringLiteral("/");
}

QString FileSystemModel::filePathAt(int row) const
{
    return row >= 0 && row < m_visible.size() ? m_entries.at(m_visible.at(row)).path : QString();
}

QString FileSystemModel::fileNameAt(int row) const
{
    return row >= 0 && row < m_visible.size() ? m_entries.at(m_visible.at(row)).name : QString();
}

bool FileSystemModel::isDirectoryAt(int row) const
{
    return row >= 0 && row < m_visible.size() && m_entries.at(m_visible.at(row)).isDir;
}

qint64 FileSystemModel::sizeAt(int row) const
{
    return row >= 0 && row < m_visible.size() ? m_entries.at(m_visible.at(row)).size : 0;
}

int FileSystemModel::indexOfPath(const QString &path) const
{
    const QString cleaned = QDir::cleanPath(path);
    for (int i = 0; i < m_visible.size(); ++i) {
        if (m_entries.at(m_visible.at(i)).path == cleaned)
            return i;
    }
    return -1;
}

void FileSystemModel::openIndex(int row)
{
    if (row < 0 || row >= m_visible.size())
        return;
    const FileEntry &entry = m_entries.at(m_visible.at(row));
    if (entry.isDir)
        setPath(entry.path);
    else
        emit navigationRequested(entry.path);
}

void FileSystemModel::scheduleLoad(const QString &path)
{
    const int generation = ++m_generation;

    m_loading = true;
    emit loadingChanged();

    m_entries.clear();
    m_visible.clear();
    beginResetModel();
    endResetModel();
    emit countChanged();

    [[maybe_unused]] QFuture<void> future = QtConcurrent::run([this, path, generation] {
        QVector<FileEntry> entries = readDirectory(path);
        QMetaObject::invokeMethod(this, [this, entries = std::move(entries), generation] {
            if (generation != m_generation.load())
                return; // a newer request superseded this one

            m_entries = std::move(entries);
            rebuildVisible();

            m_loading = false;
            emit loadingChanged();
        }, Qt::QueuedConnection);
    });
}

QVector<FileEntry> FileSystemModel::readDirectory(const QString &path)
{
    QVector<FileEntry> result;
    QMimeDatabase mimeDb;

    QDir dir(path);
    const QFileInfoList infos = dir.entryInfoList(
        QDir::NoDotAndDotDot | QDir::AllEntries | QDir::Hidden | QDir::System,
        QDir::DirsFirst | QDir::Name | QDir::IgnoreCase | QDir::LocaleAware);

    result.reserve(infos.size());

    for (const QFileInfo &info : infos) {
        FileEntry entry;
        entry.name = info.fileName();
        entry.path = info.absoluteFilePath();
        entry.isDir = info.isDir();
        entry.isSymlink = info.isSymLink();
        entry.size = entry.isDir ? 0 : info.size();
        entry.modified = info.lastModified();
        entry.permissions = permissionsString(info.permissions());
        entry.mimeType = mimeDb.mimeTypeForFile(entry.path).name();
        entry.iconName = iconNameFor(entry);
        result.push_back(std::move(entry));
    }

    return result;
}

QString FileSystemModel::permissionsString(QFileDevice::Permissions perms)
{
    QString result(9, QLatin1Char('-'));
    auto set = [&result](int index, bool value) {
        if (value)
            result[index] = QLatin1Char('r');
    };
    set(0, perms.testFlag(QFile::ReadOwner));
    set(3, perms.testFlag(QFile::ReadGroup));
    set(6, perms.testFlag(QFile::ReadOther));
    auto write = [&result](int index, bool value) {
        if (value)
            result[index] = QLatin1Char('w');
    };
    write(1, perms.testFlag(QFile::WriteOwner));
    write(4, perms.testFlag(QFile::WriteGroup));
    write(7, perms.testFlag(QFile::WriteOther));
    auto exec = [&result](int index, bool value) {
        if (value)
            result[index] = QLatin1Char('x');
    };
    exec(2, perms.testFlag(QFile::ExeOwner));
    exec(5, perms.testFlag(QFile::ExeGroup));
    exec(8, perms.testFlag(QFile::ExeOther));
    return result;
}

QString FileSystemModel::iconNameFor(const FileEntry &entry)
{
    if (entry.isDir)
        return QStringLiteral("folder");

    const QString suffix = QFileInfo(entry.name).suffix().toLower();

    static const QStringList imageExts = { "png", "jpg", "jpeg", "gif", "bmp", "webp", "svg", "tiff", "heic", "ico" };
    static const QStringList videoExts = { "mp4", "mkv", "avi", "mov", "webm", "mpg", "mpeg", "flv" };
    static const QStringList audioExts = { "mp3", "flac", "ogg", "wav", "m4a", "opus", "aac", "wma" };
    static const QStringList archiveExts = { "zip", "tar", "gz", "bz2", "xz", "7z", "rar", "zst" };

    // Generic code fallback for extensions with no language-specific icon.
    static const QStringList codeExts = { "hxx", "hh", "m", "mm", "dart", "kt", "kts", "scala", "swift", "clj", "ex", "exs", "erl", "hrl", "fs", "fsi", "nim", "v", "sol", "asm", "s", "ada", "adb", "ads", "pas", "pp", "inc", "inl", "m4", "awk", "sed", "ps1", "bat", "cmd", "fish" };
    static const QStringList docExts = { "pdf", "doc", "docx", "odt", "txt", "md", "rtf", "tex", "epub" };

    // Language-specific freedesktop icon names. The installed icon theme
    // (e.g. Papirus) renders each as its own language logo; anything the
    // theme lacks falls back to the generic bundled "code" glyph.
    static const QHash<QString, QString> codeIcons = {
        { "c",       "text-x-csrc" },
        { "h",       "text-x-chdr" },
        { "cc",      "text-x-c++src" },
        { "cpp",     "text-x-c++src" },
        { "cxx",     "text-x-c++src" },
        { "hpp",     "text-x-c++hdr" },
        { "py",      "text-x-python" },
        { "rb",      "text-x-ruby" },
        { "pl",      "text-x-perl" },
        { "php",     "application-x-php" },
        { "js",      "text-x-javascript" },
        { "mjs",     "text-x-javascript" },
        { "ts",      "text-x-typescript" },
        { "java",    "text-x-java" },
        { "go",      "text-x-go" },
        { "rs",      "text-x-rust" },
        { "sh",      "text-x-shellscript" },
        { "bash",    "text-x-shellscript" },
        { "zsh",     "text-x-shellscript" },
        { "lua",     "text-x-lua" },
        { "r",       "text-x-r" },
        { "sql",     "text-x-sql" },
        { "html",    "text-html" },
        { "htm",     "text-html" },
        { "css",     "text-css" },
        { "xml",     "text-xml" },
        { "json",    "application-json" },
        { "toml",    "application-toml" },
        { "yaml",    "text-x-yaml" },
        { "yml",     "text-x-yaml" },
        { "cmake",   "text-x-cmake" },
        { "qml",     "text-x-qml" },
        { "make",    "text-x-makefile" },
        { "mk",      "text-x-makefile" },
        { "nix",     "text-x-nix" },
        { "zig",     "text-x-zig" },
    };

    if (imageExts.contains(suffix))
        return QStringLiteral("image");
    if (videoExts.contains(suffix))
        return QStringLiteral("video");
    if (audioExts.contains(suffix))
        return QStringLiteral("audio");
    if (archiveExts.contains(suffix))
        return QStringLiteral("archive");
    if (codeIcons.contains(suffix))
        return codeIcons.value(suffix);
    if (codeExts.contains(suffix))
        return QStringLiteral("code");
    if (docExts.contains(suffix))
        return QStringLiteral("document");

    // Suffix-less or composite filenames commonly used in projects.
    const QString base = QFileInfo(entry.name).fileName();
    if (base == QLatin1String("Makefile"))
        return QStringLiteral("text-x-makefile");
    if (base == QLatin1String("CMakeLists.txt"))
        return QStringLiteral("text-x-cmake");
    if (base == QLatin1String("Dockerfile"))
        return QStringLiteral("text-x-docker");
    if (base == QLatin1String("flake.nix"))
        return QStringLiteral("text-x-nix");

    return QStringLiteral("file");
}
