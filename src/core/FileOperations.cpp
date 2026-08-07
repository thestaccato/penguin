#include "FileOperations.h"

#include <QClipboard>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QMetaObject>
#include <QMimeData>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QUrl>
#include <QtConcurrent>

// ============================================================================
//  Clipboard
// ============================================================================

FileOperations::FileOperations(QObject *parent)
    : QObject(parent)
{
}

void FileOperations::copyToClipboard(const QStringList &paths, bool cut)
{
    m_clipboard.clear();
    for (const QString &path : paths) {
        if (QFileInfo::exists(path))
            m_clipboard << path;
    }
    m_clipboardCut = cut && !m_clipboard.isEmpty();

    if (!m_clipboard.isEmpty()) {
        auto *data = new QMimeData;
        QList<QUrl> urls;
        urls.reserve(m_clipboard.size());
        for (const QString &path : m_clipboard)
            urls << QUrl::fromLocalFile(path);
        data->setUrls(urls);
        QGuiApplication::clipboard()->setMimeData(data);
    }
    emit clipboardChanged();
}

void FileOperations::clearClipboard()
{
    if (m_clipboard.isEmpty() && !m_clipboardCut)
        return;
    m_clipboard.clear();
    m_clipboardCut = false;
    emit clipboardChanged();
}

bool FileOperations::clipboardContains(const QString &path) const
{
    return m_clipboard.contains(QDir::cleanPath(path));
}

void FileOperations::copyTextToClipboard(const QString &text) const
{
    QGuiApplication::clipboard()->setText(text);
}

// ============================================================================
//  Public operations
// ============================================================================

void FileOperations::copy(const QStringList &sources, const QString &targetDir)
{
    const QString tgt = QDir::cleanPath(targetDir);
    runAsync([sources, tgt](QStringList &errors) {
        for (const QString &source : sources) {
            const QFileInfo info(source);
            if (!info.exists() || targetInsideSource(source, tgt))
                continue;
            const QString dst = tgt + QLatin1Char('/') + uniqueName(tgt, info.fileName());
            if (!copyRecursively(source, dst))
                errors << source;
        }
    });
}

void FileOperations::move(const QStringList &sources, const QString &targetDir)
{
    const QString tgt = QDir::cleanPath(targetDir);
    runAsync([sources, tgt](QStringList &errors) {
        for (const QString &source : sources) {
            const QFileInfo info(source);
            if (!info.exists() || targetInsideSource(source, tgt))
                continue;
            // Moving an item within its own directory is a no-op.
            if (info.dir().canonicalPath() == tgt)
                continue;
            const QString dst = tgt + QLatin1Char('/') + uniqueName(tgt, info.fileName());
            if (!moveItem(source, dst))
                errors << source;
        }
    });
}

void FileOperations::copyOrMove(const QStringList &sources, const QString &targetDir)
{
    const QString tgt = QDir::cleanPath(targetDir);
    runAsync([sources, tgt](QStringList &errors) {
        for (const QString &source : sources) {
            const QFileInfo info(source);
            if (!info.exists() || targetInsideSource(source, tgt))
                continue;
            if (info.dir().canonicalPath() == tgt)
                continue; // dropped back into the folder it already lives in
            const QString dst = tgt + QLatin1Char('/') + uniqueName(tgt, info.fileName());
            if (sameDevice(source, tgt)) {
                if (!moveItem(source, dst))
                    errors << source;
            } else if (!copyRecursively(source, dst)) {
                errors << source;
            }
        }
    });
}

void FileOperations::pasteClipboard(const QString &targetDir)
{
    QStringList sources = m_clipboard;
    bool cut = m_clipboardCut;

    // Fall back to a file selection copied in another application.
    if (sources.isEmpty()) {
        const QMimeData *data = QGuiApplication::clipboard()->mimeData();
        if (data && data->hasUrls()) {
            for (const QUrl &url : data->urls()) {
                if (url.isLocalFile())
                    sources << url.toLocalFile();
            }
        }
    }

    if (sources.isEmpty())
        return;

    if (cut) {
        m_clipboard.clear();
        m_clipboardCut = false;
        emit clipboardChanged();
    }

    const QString tgt = QDir::cleanPath(targetDir);
    runAsync([sources, cut, tgt](QStringList &errors) {
        for (const QString &source : sources) {
            const QFileInfo info(source);
            if (!info.exists())
                continue;
            if (info.dir().canonicalPath() == tgt && cut)
                continue; // pasting cut items back into their own folder
            const QString dst = tgt + QLatin1Char('/') + uniqueName(tgt, info.fileName());
            if (cut) {
                if (!moveItem(source, dst))
                    errors << source;
            } else if (!copyRecursively(source, dst)) {
                errors << source;
            }
        }
    });
}

void FileOperations::trash(const QStringList &paths)
{
    runAsync([paths](QStringList &errors) {
        for (const QString &path : paths) {
            QString error;
            if (!moveToTrash(path, &error))
                errors << path;
        }
    });
}

void FileOperations::deletePermanently(const QStringList &paths)
{
    runAsync([paths](QStringList &errors) {
        for (const QString &path : paths) {
            if (!removeRecursively(path))
                errors << path;
        }
    });
}

QString FileOperations::newFolder(const QString &parentDir)
{
    QDir dir(parentDir);
    if (!dir.exists())
        return {};

    const QString base = QStringLiteral("New Folder");
    QString name = base;
    for (int i = 2; dir.exists(name); ++i)
        name = QStringLiteral("%1 %2").arg(base).arg(i);
    if (dir.mkdir(name))
        return dir.filePath(name);
    return {};
}

bool FileOperations::rename(const QString &path, const QString &newName)
{
    const QString cleaned = newName.trimmed();
    if (cleaned.isEmpty() || cleaned.contains(QLatin1Char('/')))
        return false;

    const QFileInfo info(path);
    const QString target = info.dir().filePath(cleaned);
    if (target == info.absoluteFilePath())
        return true;
    if (QFileInfo::exists(target))
        return false;
    return QFile::rename(path, target);
}

// ============================================================================
//  Async plumbing
// ============================================================================

void FileOperations::runAsync(const std::function<void(QStringList &errors)> &worker)
{
    if (m_busy)
        return;
    m_busy = true;
    emit busyChanged();

    [[maybe_unused]] QFuture<void> future = QtConcurrent::run([this, worker] {
        QStringList errors;
        worker(errors);
        QMetaObject::invokeMethod(this, [this, errors] {
            m_busy = false;
            emit busyChanged();
            if (!errors.isEmpty())
                emit failed(errors.join(QLatin1String("\n")));
            emit finished();
        }, Qt::QueuedConnection);
    });
}

// ============================================================================
//  Filesystem helpers
// ============================================================================

bool FileOperations::sameDevice(const QString &a, const QString &b)
{
    const QStorageInfo sa(QFileInfo(a).absoluteFilePath());
    const QStorageInfo sb(QFileInfo(b).absoluteFilePath());
    if (!sa.isValid() || !sb.isValid())
        return false;
    return sa.device() == sb.device();
}

QString FileOperations::uniqueName(const QString &dir, const QString &name)
{
    if (!QFileInfo::exists(dir + QLatin1Char('/') + name))
        return name;

    const QFileInfo info(name);
    const QString stem = info.completeBaseName();
    const QString suffix = info.completeSuffix().isEmpty()
        ? QString()
        : QStringLiteral(".") + info.completeSuffix();
    for (int i = 1; i < 10000; ++i) {
        const QString candidate = QStringLiteral("%1 (copy%2)%3")
                                      .arg(stem,
                                           i > 1 ? QStringLiteral(" %1").arg(i) : QString(),
                                           suffix);
        if (!QFileInfo::exists(dir + QLatin1Char('/') + candidate))
            return candidate;
    }
    return name;
}

bool FileOperations::targetInsideSource(const QString &source, const QString &targetDir)
{
    const QString src = QDir::cleanPath(source);
    const QString tgt = QDir::cleanPath(targetDir);
    return tgt == src || tgt.startsWith(src + QLatin1Char('/'));
}

bool FileOperations::copyRecursively(const QString &src, const QString &dst)
{
    const QFileInfo info(src);
    if (!info.isDir() || info.isSymLink()) {
        return QFile::copy(src, dst);
    }
    if (!QDir().mkpath(dst))
        return false;
    const QDir dir(src);
    const QFileInfoList entries = dir.entryInfoList(
        QDir::NoDotAndDotDot | QDir::AllEntries | QDir::Hidden | QDir::System);
    for (const QFileInfo &entry : entries) {
        if (!copyRecursively(entry.absoluteFilePath(), dst + QLatin1Char('/') + entry.fileName()))
            return false;
    }
    return true;
}

bool FileOperations::removeRecursively(const QString &path)
{
    const QFileInfo info(path);
    if (info.isSymLink() || !info.isDir())
        return QFile::remove(path);
    return QDir(path).removeRecursively();
}

bool FileOperations::moveItem(const QString &src, const QString &dst)
{
    if (QFile::rename(src, dst))
        return true;
    // Cross-device rename failed; copy then delete the original.
    if (copyRecursively(src, dst))
        return removeRecursively(src);
    return false;
}

bool FileOperations::moveToTrash(const QString &path, QString *error)
{
    const QFileInfo info(path);
    const QString name = info.fileName();
    const QString base = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
                         + QStringLiteral("/Trash");

    if (!QDir().mkpath(base + QStringLiteral("/files"))
        || !QDir().mkpath(base + QStringLiteral("/info"))) {
        if (error)
            *error = QStringLiteral("Trash folder is not available");
        return false;
    }

    const QString trashName = uniqueName(base + QStringLiteral("/files"), name);
    const QString infoPath = base + QStringLiteral("/info/") + trashName + QStringLiteral(".trashinfo");

    QFile infoFile(infoPath);
    if (!infoFile.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        if (error)
            *error = QStringLiteral("Could not write trash metadata");
        return false;
    }
    infoFile.write("[Trash]\n");
    infoFile.write("Path="
                   + QString::fromLatin1(QUrl::toPercentEncoding(info.absoluteFilePath())).toUtf8()
                   + "\n");
    infoFile.write("DeletionDate=" + QDateTime::currentDateTime().toString(Qt::ISODate).toUtf8()
                   + "\n");
    infoFile.close();

    if (!moveItem(path, base + QStringLiteral("/files/") + trashName)) {
        QFile::remove(infoPath);
        if (error)
            *error = QStringLiteral("Could not move \"%1\" to trash").arg(name);
        return false;
    }
    return true;
}
