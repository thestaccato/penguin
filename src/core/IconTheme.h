#pragma once

#include <QQmlEngine>
#include <QObject>
#include <QString>
#include <QStringList>

class QColor;
class IconImageProvider;

// Resolves icon names to files and renders tinted, cached, HiDPI-aware
// pixmaps. Icons are looked up in this order:
//
//   1. user-provided packs in ~/.config/penguin/icons/<pack>/
//   2. the active freedesktop icon theme installed on the system
//      (themeName, e.g. "Papirus" or "Adwaita"), following its
//      index.theme Inherits chain and hicolor as the final fallback
//   3. bundled packs inside the Qt resource system (:/icons/<pack>/)
//
// QML never deals with file paths. Icon.qml asks this class for a URL and an
// IconImageProvider does the actual rendering/caching.
class IconTheme : public QObject
{
    Q_OBJECT

    Q_PROPERTY(QString activePack READ activePack WRITE setActivePack NOTIFY activePackChanged)
    Q_PROPERTY(QStringList availablePacks READ availablePacks NOTIFY availablePacksChanged)
    Q_PROPERTY(QString themeName READ themeName WRITE setThemeName NOTIFY themeNameChanged)

public:
    explicit IconTheme(QObject *parent = nullptr);

    QString activePack() const { return m_activePack; }
    void setActivePack(const QString &pack);

    QStringList availablePacks() const;

    QString themeName() const { return m_themeName; }
    void setThemeName(const QString &name);

    // Loads the "iconTheme" key from <configDir>/config.json
    // (e.g. { "iconTheme": "Papirus" }). The config value wins over the
    // PENGUIN_ICON_THEME environment variable.
    void loadConfig(const QString &configDir);

    // Directories (user override first). Used by setUserIconDir().
    void setUserIconDir(const QString &dir) { m_userIconDir = dir; }

    // URL usable as an Image::source. Embedding the pack and dpr in the URL
    // guarantees Image re-requests when either changes. bundled=true skips the
    // system icon theme so the bundled monochrome SVG is used and can be tinted
    // (needed for UI chrome icons that must be visible on any background).
    Q_INVOKABLE QString url(const QString &name, int size, const QColor &color,
                            qreal devicePixelRatio, bool bundled = false) const;

    // Resolves an icon name to a concrete file path (qrc or filesystem).
    Q_INVOKABLE QString resolve(const QString &name, const QString &pack = QString()) const;

    // Shared provider instance. The QQmlEngine that registers it takes
    // ownership, so we never delete it here.
    QQmlImageProviderBase *imageProvider() const;

public slots:
    void setActivePackSlot(const QString &pack) { setActivePack(pack); }

signals:
    void activePackChanged();
    void availablePacksChanged();
    void themeNameChanged();

private:
    QString findIconFile(const QString &name, const QString &pack, int size,
                         bool *fromSystem = nullptr, bool skipSystem = false) const;
    QString findSystemIconFile(const QString &name, int size) const;
    QString findIconInThemeDir(const QString &themePath, const QString &name,
                               int size) const;
    QStringList orderedIconDirs(const QStringList &entries, int size) const;
    QStringList systemIconRoots() const;
    QStringList inheritedThemes(const QString &themePath) const;
    static int parseIconSizeDir(const QString &dir);
    static QStringList aliasesFor(const QString &name);

    QString m_activePack = QStringLiteral("default");
    QString m_themeName = QStringLiteral("Papirus");
    QString m_userIconDir;
    mutable IconImageProvider *m_provider = nullptr;

    friend class IconImageProvider;
};
