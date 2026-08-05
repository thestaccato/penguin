#include "ThemeManager.h"

#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>

ThemeManager::ThemeManager(QObject *parent)
    : QObject(parent)
{
    apply(m_dark ? macOSDarkPalette() : macOSLightPalette());
}

void ThemeManager::setDark(bool dark)
{
    if (m_dark == dark)
        return;
    m_dark = dark;
    apply(m_dark ? macOSDarkPalette() : macOSLightPalette());
    emit darkChanged();
}

void ThemeManager::toggleDark()
{
    setDark(!m_dark);
}

void ThemeManager::loadConfig(const QString &configDir)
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

    const bool wasDark = m_dark;
    if (root.contains(QStringLiteral("dark")))
        m_dark = root.value(QStringLiteral("dark")).toBool();

    m_overrides.clear();
    const QJsonObject colors = root.value(QStringLiteral("colors")).toObject();
    const QStringList keys = {
        QStringLiteral("background"),   QStringLiteral("surface"),
        QStringLiteral("surfaceAlt"),   QStringLiteral("text"),
        QStringLiteral("secondaryText"), QStringLiteral("border"),
        QStringLiteral("accent"),       QStringLiteral("accentText"),
        QStringLiteral("hover"),        QStringLiteral("selection"),
        QStringLiteral("iconColor"),    QStringLiteral("previewBackground"),
    };
    for (const QString &key : keys) {
        const QString value = colors.value(key).toString();
        if (!value.isEmpty())
            m_overrides.insert(key, QColor(value));
    }

    apply(m_dark ? macOSDarkPalette() : macOSLightPalette());
    if (wasDark != m_dark)
        emit darkChanged();
}

// macOS Finder-inspired palettes: light neutral gray windows with a blue
// accent (SF-blue #0A84FF), plus a matching dark mode. Light is the default;
// F1 or the "dark" key in ~/.config/penguin/config.json switches. Any value
// can be overridden per-user.
ThemeManager::Palette ThemeManager::macOSLightPalette()
{
    return {
        .background = QColor(0xFF, 0xFF, 0xFF),   // window / content
        .surface = QColor(0xF2, 0xF2, 0xF7),      // sidebar, title/tab bars
        .surfaceAlt = QColor(0xE5, 0xE5, 0xEA),   // search field, headers, pills
        .text = QColor(0x1D, 0x1D, 0x1F),         // primary text
        .secondaryText = QColor(0x6E, 0x6E, 0x73),// secondary text
        .border = QColor(0xD9, 0xD9, 0xDE),       // hairline separators
        .accent = QColor(0x0A, 0x84, 0xFF),       // SF blue
        .accentText = QColor(0xFF, 0xFF, 0xFF),
        .hover = QColor(0xE4, 0xE7, 0xED),        // subtle gray-blue hover
        .selection = QColor(0x0A, 0x84, 0xFF),    // blue
        .iconColor = QColor(0x5B, 0x5D, 0x68),    // neutral gray icons
        .previewBackground = QColor(0xF2, 0xF2, 0xF7),
    };
}

ThemeManager::Palette ThemeManager::macOSDarkPalette()
{
    return {
        .background = QColor(0x1E, 0x1E, 0x1E),   // window / content
        .surface = QColor(0x2C, 0x2C, 0x2E),      // sidebar, title/tab bars
        .surfaceAlt = QColor(0x3A, 0x3A, 0x3C),   // search field, headers, pills
        .text = QColor(0xF5, 0xF5, 0xF7),         // primary text
        .secondaryText = QColor(0x98, 0x98, 0x9D),// secondary text
        .border = QColor(0x38, 0x38, 0x3A),       // hairline separators
        .accent = QColor(0x0A, 0x84, 0xFF),       // SF blue
        .accentText = QColor(0xFF, 0xFF, 0xFF),
        .hover = QColor(0x3A, 0x3A, 0x3C),        // hover
        .selection = QColor(0x0A, 0x84, 0xFF),    // blue
        .iconColor = QColor(0xC7, 0xC7, 0xCC),    // neutral gray icons
        .previewBackground = QColor(0x2C, 0x2C, 0x2E),
    };
}

void ThemeManager::apply(Palette palette)
{
    if (!m_overrides.isEmpty()) {
        const auto get = [this](const char *key) {
            return m_overrides.value(QLatin1String(key));
        };
        if (m_overrides.contains(QStringLiteral("background"))) palette.background = get("background");
        if (m_overrides.contains(QStringLiteral("surface"))) palette.surface = get("surface");
        if (m_overrides.contains(QStringLiteral("surfaceAlt"))) palette.surfaceAlt = get("surfaceAlt");
        if (m_overrides.contains(QStringLiteral("text"))) palette.text = get("text");
        if (m_overrides.contains(QStringLiteral("secondaryText"))) palette.secondaryText = get("secondaryText");
        if (m_overrides.contains(QStringLiteral("border"))) palette.border = get("border");
        if (m_overrides.contains(QStringLiteral("accent"))) palette.accent = get("accent");
        if (m_overrides.contains(QStringLiteral("accentText"))) palette.accentText = get("accentText");
        if (m_overrides.contains(QStringLiteral("hover"))) palette.hover = get("hover");
        if (m_overrides.contains(QStringLiteral("selection"))) palette.selection = get("selection");
        if (m_overrides.contains(QStringLiteral("iconColor"))) palette.iconColor = get("iconColor");
        if (m_overrides.contains(QStringLiteral("previewBackground"))) palette.previewBackground = get("previewBackground");
    }
    m_p = palette;
    emit paletteChanged();
}
