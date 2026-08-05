#pragma once

#include <QColor>
#include <QHash>
#include <QObject>
#include <QString>

class ThemeManager : public QObject
{
    Q_OBJECT

    Q_PROPERTY(bool dark READ dark WRITE setDark NOTIFY darkChanged)
    Q_PROPERTY(QColor background READ background NOTIFY paletteChanged)
    Q_PROPERTY(QColor surface READ surface NOTIFY paletteChanged)
    Q_PROPERTY(QColor surfaceAlt READ surfaceAlt NOTIFY paletteChanged)
    Q_PROPERTY(QColor text READ text NOTIFY paletteChanged)
    Q_PROPERTY(QColor secondaryText READ secondaryText NOTIFY paletteChanged)
    Q_PROPERTY(QColor border READ border NOTIFY paletteChanged)
    Q_PROPERTY(QColor accent READ accent NOTIFY paletteChanged)
    Q_PROPERTY(QColor accentText READ accentText NOTIFY paletteChanged)
    Q_PROPERTY(QColor hover READ hover NOTIFY paletteChanged)
    Q_PROPERTY(QColor selection READ selection NOTIFY paletteChanged)
    Q_PROPERTY(QColor iconColor READ iconColor NOTIFY paletteChanged)
    Q_PROPERTY(QColor previewBackground READ previewBackground NOTIFY paletteChanged)

public:
    explicit ThemeManager(QObject *parent = nullptr);

    bool dark() const { return m_dark; }
    void setDark(bool dark);

    Q_INVOKABLE void toggleDark();

    // Loads optional per-user overrides from <configDir>/config.json:
    //   { "dark": true, "colors": { "accent": "#cba6f7", ... } }
    // The "iconTheme" key in the same file is handled by IconTheme.
    // Overrides stick to the palette regardless of light/dark mode.
    Q_INVOKABLE void loadConfig(const QString &configDir);

    QColor background() const { return m_p.background; }
    QColor surface() const { return m_p.surface; }
    QColor surfaceAlt() const { return m_p.surfaceAlt; }
    QColor text() const { return m_p.text; }
    QColor secondaryText() const { return m_p.secondaryText; }
    QColor border() const { return m_p.border; }
    QColor accent() const { return m_p.accent; }
    QColor accentText() const { return m_p.accentText; }
    QColor hover() const { return m_p.hover; }
    QColor selection() const { return m_p.selection; }
    QColor iconColor() const { return m_p.iconColor; }
    QColor previewBackground() const { return m_p.previewBackground; }

signals:
    void darkChanged();
    void paletteChanged();

private:
    struct Palette
    {
        QColor background;
        QColor surface;
        QColor surfaceAlt;
        QColor text;
        QColor secondaryText;
        QColor border;
        QColor accent;
        QColor accentText;
        QColor hover;
        QColor selection;
        QColor iconColor;
        QColor previewBackground;
    };

    static Palette macOSLightPalette();
    static Palette macOSDarkPalette();

    void apply(Palette palette);

    bool m_dark = false;
    Palette m_p = macOSLightPalette();
    QHash<QString, QColor> m_overrides;
};
