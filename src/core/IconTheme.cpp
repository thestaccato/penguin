#include "IconTheme.h"

#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QIcon>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPainter>
#include <QPixmapCache>
#include <QQuickImageProvider>
#include <QQmlEngine>
#include <QSvgRenderer>
#include <QUrl>
#include <QUrlQuery>

#include <algorithm>

// Renders SVG icons, optionally tinting monochrome ones, at the target device
// pixel ratio. Results are cached in QPixmapCache keyed by pack+name+size+color+dpr.
class IconImageProvider : public QQuickImageProvider
{
public:
    explicit IconImageProvider(const IconTheme *theme)
        : QQuickImageProvider(QQmlImageProviderBase::Pixmap)
        , m_theme(theme)
    {
    }

    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) override
    {
        const auto parts = id.split(u'?', Qt::KeepEmptyParts);
        const QString name = parts.isEmpty() ? QStringLiteral("file") : parts.first();

        int iconSize = 24;
        qreal dpr = 1.0;
        QColor tint; // default: keep the SVG's own colors
        QString pack = m_theme->m_activePack;
        bool bundled = false;

        if (parts.size() > 1) {
            const auto query = QUrlQuery(QUrl(QStringLiteral("?") + parts.at(1)));
            if (query.hasQueryItem(QStringLiteral("size")))
                iconSize = qMax(1, query.queryItemValue(QStringLiteral("size")).toInt());
            if (query.hasQueryItem(QStringLiteral("dpr")))
                dpr = qMax(qreal(1.0), query.queryItemValue(QStringLiteral("dpr")).toDouble());
            if (query.hasQueryItem(QStringLiteral("pack")))
                pack = query.queryItemValue(QStringLiteral("pack"));
            if (query.hasQueryItem(QStringLiteral("color")))
                tint = QColor(query.queryItemValue(QStringLiteral("color")));
            if (query.hasQueryItem(QStringLiteral("bundled")))
                bundled = query.queryItemValue(QStringLiteral("bundled")) == QStringLiteral("1");
        }

        // Render at 2x device resolution and let QML downscale: grid delegates
        // anchor icons at fractional pixel offsets (anchors.centerIn), and a
        // 1:1 raster sampled at a half-pixel phase looks slightly blurred on
        // GPU. Supersampling keeps edges crisp regardless of subpixel phase.
        const int pixelSize = qMax(1, qRound(iconSize * dpr * 2));

        const QString cacheKey = QStringLiteral("penguin.icon|%1|%2|%3|%4|%5|%6")
                                     .arg(pack, name, QString::number(iconSize),
                                          QString::number(dpr),
                                          tint.isValid() ? tint.name(QColor::HexArgb) : QStringLiteral("-"),
                                          bundled ? QStringLiteral("b") : QStringLiteral("-"));

        QPixmap cached;
        if (QPixmapCache::find(cacheKey, &cached))
            return cached;

        QImage image(pixelSize, pixelSize, QImage::Format_ARGB32_Premultiplied);
        image.fill(Qt::transparent);
        image.setDevicePixelRatio(dpr * 2);

        QPainter painter(&image);
        painter.setRenderHint(QPainter::Antialiasing);
        painter.setRenderHint(QPainter::SmoothPixmapTransform);

        const QRectF bounds(0, 0, iconSize, iconSize);

        // System theme icons already carry their own colors (e.g. Papirus), so
        // they are rendered untouched. Only bundled/user-pack monochrome icons
        // get tinted.
        bool fromSystem = false;
        const QString file = m_theme->findIconFile(name, pack, iconSize, &fromSystem, bundled);
        if (!file.isEmpty()) {
            QSvgRenderer renderer(file);
            if (renderer.isValid()) {
                renderer.render(&painter, bounds);
            } else {
                drawFallback(&painter, bounds);
            }
        } else {
            drawFallback(&painter, bounds);
        }

        if (tint.isValid() && tint.alpha() > 0 && !fromSystem) {
            painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
            painter.fillRect(bounds, tint);
        }
        painter.end();

        QPixmap pixmap = QPixmap::fromImage(image);
        QPixmapCache::insert(cacheKey, pixmap);
        return pixmap;
    }

private:
    void drawFallback(QPainter *painter, const QRectF &bounds) const
    {
        const qreal w = bounds.width();
        const qreal h = bounds.height();
        painter->setPen(Qt::NoPen);
        painter->setBrush(QColor(0x88, 0x88, 0x88));
        painter->drawRoundedRect(QRectF(w * 0.18, h * 0.12, w * 0.64, h * 0.76),
                                 w * 0.06, h * 0.06);
        painter->setBrush(QColor(0xBB, 0xBB, 0xBB));
        painter->drawRoundedRect(QRectF(w * 0.30, h * 0.34, w * 0.40, h * 0.06),
                                 w * 0.03, h * 0.03);
        painter->drawRoundedRect(QRectF(w * 0.30, h * 0.50, w * 0.40, h * 0.06),
                                 w * 0.03, h * 0.03);
        painter->drawRoundedRect(QRectF(w * 0.30, h * 0.66, w * 0.24, h * 0.06),
                                 w * 0.03, h * 0.03);
    }

    const IconTheme *m_theme;
};

IconTheme::IconTheme(QObject *parent)
    : QObject(parent)
{
    // Supersampled 2x icon rasters (see IconImageProvider::requestPixmap) need
    // more room than the default 10MB cache; 64MB holds ~100 grid icons at 2x.
    QPixmapCache::setCacheLimit(64 * 1024);

    // Default to Papirus, which is colorful and widely installed. Precedence:
    // config.json ("iconTheme") > PENGUIN_ICON_THEME env var > "Papirus".
    // Everything falls back to the bundled pack when the theme is missing.
    const QByteArray override = qgetenv("PENGUIN_ICON_THEME");
    if (!override.isEmpty())
        m_themeName = QString::fromLocal8Bit(override);
}

void IconTheme::setThemeName(const QString &name)
{
    if (m_themeName == name)
        return;
    m_themeName = name;
    emit themeNameChanged();
}

void IconTheme::loadConfig(const QString &configDir)
{
    if (configDir.isEmpty())
        return;
    QFile file(configDir + QStringLiteral("/config.json"));
    if (!file.open(QIODevice::ReadOnly))
        return;
    QJsonParseError error;
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &error);
    if (error.error != QJsonParseError::NoError || !doc.isObject())
        return;
    const QJsonObject root = doc.object();
    if (root.contains(QStringLiteral("iconTheme")))
        setThemeName(root.value(QStringLiteral("iconTheme")).toString());
}

void IconTheme::setActivePack(const QString &pack)
{
    const QStringList packs = availablePacks();
    const QString normalized = packs.contains(pack) ? pack : QStringLiteral("default");
    if (m_activePack == normalized)
        return;
    m_activePack = normalized;
    emit activePackChanged();
}

QStringList IconTheme::availablePacks() const
{
    QStringList result;

    QDir userRoot(m_userIconDir);
    if (userRoot.exists())
        result << userRoot.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);

    const QDir resRoot(QStringLiteral(":/icons"));
    for (const QString &dir : resRoot.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name)) {
        if (!result.contains(dir))
            result << dir;
    }

    return result;
}

QString IconTheme::url(const QString &name, int size, const QColor &color,
                       qreal devicePixelRatio, bool bundled) const
{
    // Percent-encode: a bare '#' would be parsed as a URL fragment by the
    // Image loader, dropping the tint and leaving black silhouettes.
    const QByteArray colorPart =
        color.isValid() && color.alpha() > 0 ? QUrl::toPercentEncoding(color.name(QColor::HexArgb))
                                             : QByteArray();

    return QStringLiteral("image://penguin-icons/%1?size=%2&dpr=%3&pack=%4%5%6")
        .arg(name, QString::number(size), QString::number(devicePixelRatio, 'f', 2), m_activePack,
             colorPart.isEmpty() ? QString()
                                 : QStringLiteral("&color=") + QString::fromLatin1(colorPart),
             bundled ? QStringLiteral("&bundled=1") : QString());
}

QString IconTheme::resolve(const QString &name, const QString &pack) const
{
    return findIconFile(name, pack.isEmpty() ? m_activePack : pack, 24);
}

QString IconTheme::findIconFile(const QString &name, const QString &pack, int size,
                                bool *fromSystem, bool skipSystem) const
{
    static const QStringList suffixes = { QStringLiteral(".svg"), QStringLiteral(".png") };

    // 1. User-provided pack overrides everything.
    if (!m_userIconDir.isEmpty()) {
        for (const QString &suffix : suffixes) {
            const QString path = QStringLiteral("%1/%2/%3%4")
                                     .arg(m_userIconDir, pack, name, suffix);
            if (QFile::exists(path))
                return path;
        }
    }

    // 2. Installed freedesktop icon theme (Papirus, Adwaita, breeze, hicolor...).
    //    Skipped when the caller wants a tintable bundled icon.
    if (!skipSystem) {
        const QString system = findSystemIconFile(name, size);
        if (!system.isEmpty()) {
            if (fromSystem)
                *fromSystem = true;
            return system;
        }
    }

    // 3. Bundled packs.
    for (const QString &suffix : suffixes) {
        const QString path = QStringLiteral(":/icons/%1/%2%3").arg(pack, name, suffix);
        if (QFile::exists(path))
            return path;
    }

    // 4. Bundled default pack so unknown names degrade gracefully.
    for (const QString &suffix : suffixes) {
        const QString path = QStringLiteral(":/icons/default/%1%2").arg(name, suffix);
        if (QFile::exists(path))
            return path;
    }

    // 5. Code-family last resort. Language mime icons (text-x-python, ...)
    //    exist in themed systems but not in the bundled pack. Resolve
    //    anything the theme is missing to the generic bundled code glyph so
    //    code files never render as a blank placeholder.
    if (name.startsWith(QStringLiteral("text-x-"))
        || name == QStringLiteral("text-html")
        || name == QStringLiteral("text-css")
        || name == QStringLiteral("text-xml")
        || name.startsWith(QStringLiteral("application-"))) {
        for (const QString &suffix : suffixes) {
            const QString path = QStringLiteral(":/icons/default/code%1").arg(suffix);
            if (QFile::exists(path))
                return path;
        }
    }

    if (fromSystem)
        *fromSystem = false;
    return QString();
}

QString IconTheme::findSystemIconFile(const QString &name, int size) const
{
    if (m_themeName.isEmpty())
        return QString();

    const QStringList roots = systemIconRoots();
    const QStringList names = aliasesFor(name);

    // Theme chain: the configured theme, then whatever it inherits
    // (index.theme "Inherits="), then hicolor as the spec's final fallback.
    QStringList themes;
    themes << m_themeName;
    for (const QString &root : roots) {
        const QString themeDir = root + QLatin1Char('/') + m_themeName;
        if (QFile::exists(themeDir + QStringLiteral("/index.theme"))) {
            for (const QString &inherited : inheritedThemes(themeDir)) {
                if (!themes.contains(inherited))
                    themes << inherited;
            }
            break;
        }
    }
    if (!themes.contains(QStringLiteral("hicolor")))
        themes << QStringLiteral("hicolor");

    for (const QString &theme : themes) {
        for (const QString &root : roots) {
            const QString themePath = root + QLatin1Char('/') + theme;
            if (!QDir(themePath).exists())
                continue;
            for (const QString &candidate : names) {
                const QString hit = findIconInThemeDir(themePath, candidate, size);
                if (!hit.isEmpty())
                    return hit;
            }
        }
    }
    return QString();
}

QString IconTheme::findIconInThemeDir(const QString &themePath, const QString &name,
                                      int size) const
{
    static const QStringList suffixes = { QStringLiteral(".svg"), QStringLiteral(".png") };
    QDir themeDir(themePath);

    // Separate top-level entries into size-like dirs ("16x16", "scalable")
    // and category-like dirs ("places", "actions").
    QStringList sizedDirs, categories;
    for (const QString &entry : themeDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        if (parseIconSizeDir(entry) > 0 || entry == QStringLiteral("scalable"))
            sizedDirs << entry;
        else
            categories << entry;
    }

    // Order size dirs so the artwork is never upscaled from a smaller
    // per-size rendition: prefer the smallest dir that is >= the requested
    // size (downscale), then the scalable master, then any smaller dirs
    // (largest first). Per-size SVGs (e.g. Papirus 16/22/24/32/48/64/128)
    // are hand-tuned for their resolution; blowing a 22px design up to 24px
    // is what makes icons look soft next to Dolphin.
    QStringList ordered = orderedIconDirs(sizedDirs, size);

    // Layout A: <size>|scalable/<category>/<name>.ext  (Papirus, hicolor, adwaita)
    for (const QString &sizeDir : ordered) {
        const QDir catRoot(themePath + QLatin1Char('/') + sizeDir);
        for (const QString &category : catRoot.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            for (const QString &suffix : suffixes) {
                const QString file = QStringLiteral("%1/%2/%3%4")
                                         .arg(catRoot.absolutePath(), category, name, suffix);
                if (QFile::exists(file))
                    return file;
            }
        }
    }

    // Layout B: <category>/<size>|scalable/<name>.ext  (breeze, adwaita) plus
    // icons placed directly in the category dir.
    for (const QString &category : categories) {
        const QDir sizeRoot(themePath + QLatin1Char('/') + category);
        QStringList sub;
        for (const QString &entry : sizeRoot.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
            if (parseIconSizeDir(entry) > 0 || entry == QStringLiteral("scalable"))
                sub << entry;
        }
        for (const QString &sizeDir : orderedIconDirs(sub, size)) {
            for (const QString &suffix : suffixes) {
                const QString file = QStringLiteral("%1/%2/%3%4")
                                         .arg(sizeRoot.absolutePath(), sizeDir, name, suffix);
                if (QFile::exists(file))
                    return file;
            }
        }
        for (const QString &suffix : suffixes) {
            const QString file = QStringLiteral("%1/%2%3")
                                     .arg(sizeRoot.absolutePath(), name, suffix);
            if (QFile::exists(file))
                return file;
        }
    }

    return QString();
}

QStringList IconTheme::orderedIconDirs(const QStringList &entries, int size) const
{
    struct Sized {
        int width;
        QString name;
    };
    QList<Sized> sized;
    QStringList scalable;
    QStringList others;
    for (const QString &entry : entries) {
        const int w = parseIconSizeDir(entry);
        if (entry == QStringLiteral("scalable")) {
            scalable << entry;
        } else if (w > 0) {
            sized.append({ w, entry });
        } else {
            others << entry;
        }
    }
    std::sort(sized.begin(), sized.end(),
              [](const Sized &a, const Sized &b) { return a.width < b.width; });

    QStringList result;
    for (const Sized &s : sized) // downscale: smallest dir >= size first
        if (s.width >= size)
            result << s.name;
    result << scalable; // scalable master: designed to be resized freely
    for (auto it = sized.crbegin(); it != sized.crend(); ++it) // upscale: largest first
        if (it->width < size)
            result << it->name;
    result << others;
    return result;
}

QStringList IconTheme::systemIconRoots() const
{
    QStringList roots = QIcon::themeSearchPaths();

    auto add = [&roots](const QString &path) {
        if (!path.isEmpty() && !roots.contains(path))
            roots.append(path);
    };

    // Some backends (offscreen/minimal) return a minimal search path, so
    // augment with the XDG icon dirs explicitly.
    const QString home = QDir::homePath();
    const QByteArray dataHome = qgetenv("XDG_DATA_HOME");
    add(dataHome.isEmpty() ? home + QStringLiteral("/.local/share/icons")
                           : QString::fromLocal8Bit(dataHome) + QStringLiteral("/icons"));

    const QByteArray dataDirs = qgetenv("XDG_DATA_DIRS");
    const QStringList dirs = dataDirs.isEmpty()
        ? QStringList{ QStringLiteral("/usr/local/share"), QStringLiteral("/usr/share") }
        : QString::fromLocal8Bit(dataDirs).split(QLatin1Char(':'), Qt::SkipEmptyParts);
    for (const QString &dir : dirs)
        add(dir + QStringLiteral("/icons"));

    add(home + QStringLiteral("/.icons"));
    return roots;
}

QStringList IconTheme::inheritedThemes(const QString &themePath) const
{
    QStringList result;
    QFile file(themePath + QStringLiteral("/index.theme"));
    if (!file.open(QIODevice::ReadOnly))
        return result;

    while (!file.atEnd()) {
        const QString line = QString::fromUtf8(file.readLine()).trimmed();
        if (!line.startsWith(QLatin1String("Inherits=")))
            continue;
        const QStringList parts = line.mid(9).split(QLatin1Char(','), Qt::SkipEmptyParts);
        for (const QString &part : parts) {
            const QString theme = part.trimmed();
            if (!theme.isEmpty() && !result.contains(theme))
                result << theme;
        }
        break;
    }
    return result;
}

int IconTheme::parseIconSizeDir(const QString &dir)
{
    if (dir.contains(QLatin1Char('@')) || dir.contains(QLatin1Char('.')))
        return -1;
    const int x = dir.indexOf(QLatin1Char('x'));
    if (x <= 0)
        return -1;
    bool ok = false;
    const int w = dir.left(x).toInt(&ok);
    return (ok && w > 0) ? w : -1;
}

QStringList IconTheme::aliasesFor(const QString &name)
{
    static const QHash<QString, QStringList> aliases = {
        { QStringLiteral("folder"), { QStringLiteral("folder") } },
        { QStringLiteral("file"), { QStringLiteral("text-x-generic"), QStringLiteral("application-x-generic") } },
        { QStringLiteral("image"), { QStringLiteral("image-x-generic"), QStringLiteral("image-x-pixmap") } },
        { QStringLiteral("video"), { QStringLiteral("video-x-generic") } },
        { QStringLiteral("audio"), { QStringLiteral("audio-x-generic") } },
        { QStringLiteral("archive"), { QStringLiteral("application-x-archive"), QStringLiteral("package-x-generic") } },
        { QStringLiteral("code"), { QStringLiteral("text-x-generic"), QStringLiteral("text-x-script"), QStringLiteral("application-x-executable") } },
        { QStringLiteral("text-x-nix"), { QStringLiteral("text-x-nix"), QStringLiteral("nix-snowflake"), QStringLiteral("distributor-logo-nixos") } },
        { QStringLiteral("document"), { QStringLiteral("text-x-generic"), QStringLiteral("application-pdf"), QStringLiteral("x-office-document") } },
        { QStringLiteral("close"), { QStringLiteral("window-close") } },
        { QStringLiteral("add"), { QStringLiteral("list-add") } },
        { QStringLiteral("back"), { QStringLiteral("go-previous") } },
        { QStringLiteral("forward"), { QStringLiteral("go-next") } },
        { QStringLiteral("up"), { QStringLiteral("go-up") } },
        { QStringLiteral("home"), { QStringLiteral("go-home") } },
        { QStringLiteral("search"), { QStringLiteral("system-search"), QStringLiteral("edit-find") } },
        { QStringLiteral("refresh"), { QStringLiteral("view-refresh"), QStringLiteral("reload") } },
        { QStringLiteral("reload"), { QStringLiteral("view-refresh"), QStringLiteral("reload") } },
        { QStringLiteral("list"), { QStringLiteral("view-list-details"), QStringLiteral("view-list") } },
        { QStringLiteral("grid"), { QStringLiteral("view-grid") } },
        { QStringLiteral("moon"), { QStringLiteral("weather-clear-night") } },
        { QStringLiteral("sun"), { QStringLiteral("weather-clear") } },
        { QStringLiteral("settings"), { QStringLiteral("preferences-system"), QStringLiteral("configure") } },
        { QStringLiteral("trash"), { QStringLiteral("user-trash"), QStringLiteral("user-trash-full") } },
        { QStringLiteral("drive"), { QStringLiteral("drive-harddisk"), QStringLiteral("drive-removable-media") } },
        { QStringLiteral("network"), { QStringLiteral("network-wired"), QStringLiteral("network-workgroup") } },
        { QStringLiteral("recent"), { QStringLiteral("document-open-recent") } },
        { QStringLiteral("copy"), { QStringLiteral("edit-copy") } },
        { QStringLiteral("paste"), { QStringLiteral("edit-paste") } },
        { QStringLiteral("download"), { QStringLiteral("folder-download"), QStringLiteral("download") } },
        { QStringLiteral("preview"), { QStringLiteral("image-x-generic") } },
    };

    const auto it = aliases.constFind(name);
    if (it == aliases.constEnd())
        return { name };
    QStringList result = it.value();
    if (!result.contains(name))
        result.prepend(name);
    return result;
}

QQmlImageProviderBase *IconTheme::imageProvider() const
{
    if (!m_provider)
        m_provider = new IconImageProvider(this);
    return m_provider;
}
