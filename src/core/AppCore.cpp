#include "AppCore.h"

#include <QCoreApplication>
#include <QDesktopServices>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QUrl>
#include <QVariantMap>

AppCore::AppCore(QObject *parent)
    : QObject(parent)
{
}

QString AppCore::homeDirectory() const
{
    return QDir::homePath();
}

QString AppCore::configDirectory() const
{
    // ~/.config/penguin - a single, easy-to-edit config directory. Not
    // AppConfigLocation, which would nest the org+app name as
    // ~/.config/penguin/penguin.
    return QStandardPaths::writableLocation(QStandardPaths::ConfigLocation)
        + QStringLiteral("/penguin");
}

QString AppCore::applicationVersion() const
{
    return QCoreApplication::applicationVersion();
}

QVariantList AppCore::standardDirectories() const
{
    QVariantList result;
    const auto add = [&result](const QString &name, const QString &path) {
        if (path.isEmpty())
            return;
        QVariantMap entry;
        entry.insert(QStringLiteral("name"), name);
        entry.insert(QStringLiteral("path"), path);
        result.append(entry);
    };

    add(QStringLiteral("Home"), QStandardPaths::writableLocation(QStandardPaths::HomeLocation));
    add(QStringLiteral("Desktop"), QStandardPaths::writableLocation(QStandardPaths::DesktopLocation));
    add(QStringLiteral("Documents"), QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation));
    add(QStringLiteral("Downloads"), QStandardPaths::writableLocation(QStandardPaths::DownloadLocation));
    add(QStringLiteral("Pictures"), QStandardPaths::writableLocation(QStandardPaths::PicturesLocation));
    add(QStringLiteral("Music"), QStandardPaths::writableLocation(QStandardPaths::MusicLocation));
    add(QStringLiteral("Videos"), QStandardPaths::writableLocation(QStandardPaths::MoviesLocation));

    QVariantMap root;
    root.insert(QStringLiteral("name"), QStringLiteral("File System"));
    root.insert(QStringLiteral("path"), QStringLiteral("/"));
    result.append(root);

    return result;
}

QVariantList AppCore::drives() const
{
    QVariantList result;
    for (const QStorageInfo &volume : QStorageInfo::mountedVolumes()) {
        if (!volume.isValid() || volume.rootPath().isEmpty())
            continue;
        QVariantMap entry;
        const QString label = volume.name().isEmpty() ? volume.rootPath() : volume.name();
        entry.insert(QStringLiteral("name"), label);
        entry.insert(QStringLiteral("path"), volume.rootPath());
        entry.insert(QStringLiteral("bytesTotal"), qint64(volume.bytesTotal()));
        entry.insert(QStringLiteral("bytesFree"), qint64(volume.bytesAvailable()));
        result.append(entry);
    }
    return result;
}

QString AppCore::cleanPath(const QString &path) const
{
    return QDir::cleanPath(path);
}

void AppCore::openPath(const QString &path) const
{
    QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

QString AppCore::formatSize(qint64 bytes) const
{
    if (bytes < 1024)
        return QStringLiteral("%1 B").arg(bytes);
    const char *units[] = { "KiB", "MiB", "GiB", "TiB" };
    double value = double(bytes);
    int unit = -1;
    do {
        value /= 1024.0;
        ++unit;
    } while (value >= 1024.0 && unit < 3);
    return QStringLiteral("%1 %2").arg(value, 0, 'f', value < 10.0 ? 1 : 0).arg(QLatin1String(units[unit]));
}
