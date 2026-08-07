#include "AppCore.h"

#include <QCoreApplication>
#include <QDesktopServices>
#include <QFile>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QUrl>
#include <QVariantMap>

namespace {

// Resolve the device node behind a mount point from /proc/self/mountinfo
// (fields: mount ID, parent ID, major:minor, root, mount point, options ...).
// mountinfo escapes spaces/tabs as octal sequences, so unescape field 5.
QString deviceForMountPoint(const QString &mountPoint)
{
    QFile file(QStringLiteral("/proc/self/mountinfo"));
    if (!file.open(QIODevice::ReadOnly))
        return QString();

    while (!file.atEnd()) {
        const QByteArray line = file.readLine().trimmed();
        if (line.isEmpty())
            continue;
        const QList<QByteArray> parts = line.split(' ');
        const int dash = parts.indexOf(QByteArrayLiteral("-"));
        if (dash < 0 || parts.size() < 5)
            continue;

        // Unescape the mount point (field 5: \040 space, \011 tab, \012 LF, \134 backslash).
        const QByteArray field = parts.at(4);
        QByteArray mount;
        mount.reserve(field.size());
        for (int i = 0; i < field.size(); ++i) {
            const char c = field.at(i);
            const bool octal = c == '\\' && i + 3 < field.size()
                && field.at(i + 1) >= '0' && field.at(i + 1) <= '7'
                && field.at(i + 2) >= '0' && field.at(i + 2) <= '7'
                && field.at(i + 3) >= '0' && field.at(i + 3) <= '7';
            if (octal) {
                mount.append(char(field.mid(i + 1, 3).toInt(nullptr, 8)));
                i += 3;
            } else {
                mount.append(c);
            }
        }
        if (QString::fromUtf8(mount) != mountPoint)
            continue;

        // Source is the field right after the filesystem separator.
        if (dash + 2 < parts.size())
            return QString::fromUtf8(parts.at(dash + 2));
        return QString();
    }
    return QString();
}

// True for USB sticks, SD cards and optical drives: /sys/block/<base>/removable.
bool isRemovableDevice(const QString &deviceNode)
{
    if (!deviceNode.startsWith(QStringLiteral("/dev/")))
        return false;

    QString base = deviceNode.mid(5);
    if (base.startsWith(QStringLiteral("sr"))) // optical drives
        return true;

    const QRegularExpression partition(QStringLiteral("^(.+?)p[0-9]+$")); // nvme0n1p1
    const QRegularExpression trailingDigits(QStringLiteral("^(.*[^0-9])[0-9]+$")); // sda1
    QRegularExpressionMatch match;
    if ((match = partition.match(base)).hasMatch())
        base = match.captured(1);
    else if ((match = trailingDigits.match(base)).hasMatch())
        base = match.captured(1);

    QFile removable(QStringLiteral("/sys/block/%1/removable").arg(base));
    return removable.open(QIODevice::ReadOnly) && removable.readLine().trimmed() == "1";
}

} // namespace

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

    const QString dataHome = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    if (!dataHome.isEmpty()) {
        const QString trashPath = dataHome + QStringLiteral("/Trash/files");
        QDir().mkpath(trashPath);
        add(QStringLiteral("Trash"), trashPath);
    }

    return result;
}

QVariantList AppCore::drives() const
{
    // Only the real root filesystem is listed; all other mounted volumes are
    // omitted so the Devices section stays minimal.
    QVariantList result;
    for (const QStorageInfo &volume : QStorageInfo::mountedVolumes()) {
        if (volume.rootPath() != QStringLiteral("/"))
            continue;
        if (!volume.isValid() || volume.bytesTotal() <= 0)
            continue;

        QVariantMap entry;
        const QString label = volume.name().isEmpty() ? volume.rootPath() : volume.name();
        entry.insert(QStringLiteral("name"), label);
        entry.insert(QStringLiteral("path"), volume.rootPath());
        entry.insert(QStringLiteral("bytesTotal"), qint64(volume.bytesTotal()));
        entry.insert(QStringLiteral("bytesFree"), qint64(volume.bytesAvailable()));
        entry.insert(QStringLiteral("removable"), isRemovableDevice(deviceForMountPoint(volume.rootPath())));
        result.append(entry);
        break;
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
