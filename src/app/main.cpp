#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QGuiApplication>
#include <QImage>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPalette>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlError>
#include <QQuickWindow>
#include <QTimer>
#include <QUrl>

#include <functional>

#include "AppCore.h"
#include "FileSystemModel.h"
#include "IconTheme.h"
#include "ThemeManager.h"

static void applyThemePalette(QGuiApplication &app, const ThemeManager &theme)
{
    // Keep popup menus, dialogs and tooltips in tune with the QML chrome so
    // they do not flash back to the default light Fusion palette on dark mode.
    QPalette pal;
    pal.setColor(QPalette::Window, theme.background());
    pal.setColor(QPalette::WindowText, theme.text());
    pal.setColor(QPalette::Base, theme.surface());
    pal.setColor(QPalette::AlternateBase, theme.surfaceAlt());
    pal.setColor(QPalette::Text, theme.text());
    pal.setColor(QPalette::PlaceholderText, theme.secondaryText());
    pal.setColor(QPalette::Button, theme.surface());
    pal.setColor(QPalette::ButtonText, theme.text());
    pal.setColor(QPalette::ToolTipBase, theme.surfaceAlt());
    pal.setColor(QPalette::ToolTipText, theme.text());
    pal.setColor(QPalette::Highlight, theme.selection());
    pal.setColor(QPalette::HighlightedText, theme.accentText());
    pal.setColor(QPalette::Link, theme.accent());
    pal.setColor(QPalette::Active, QPalette::Highlight, theme.selection());
    pal.setColor(QPalette::Inactive, QPalette::Highlight, theme.selection());
    pal.setColor(QPalette::Disabled, QPalette::Text, theme.secondaryText());
    app.setPalette(pal);
}

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    QGuiApplication::setApplicationName(QStringLiteral("penguin"));
    QGuiApplication::setOrganizationName(QStringLiteral("penguin"));
    QGuiApplication::setApplicationVersion(QStringLiteral("0.1.0"));

    const bool smokeTest = app.arguments().contains(QStringLiteral("--smoke-test"));

    qmlRegisterType<FileSystemModel>("Penguin.Core", 1, 0, "FileSystemModel");

    ThemeManager theme;
    IconTheme iconTheme;
    AppCore appCore;

    // ~/.config/penguin - a single, user-editable config directory.
    const QString configDir = appCore.configDirectory();
    QDir().mkpath(configDir);

    // On first run write a minimal, self-documenting config so users can find
    // and customize Penguin from one file:
    //   {
    //       "iconTheme": "Papirus",   // installed freedesktop icon theme
    //       "dark": false,            // start in dark mode
    //       "colors": { ... }         // optional color overrides
    //   }
    const QString configFile = configDir + QStringLiteral("/config.json");
    if (!QFile::exists(configFile)) {
        QFile file(configFile);
        if (file.open(QIODevice::WriteOnly)) {
            QJsonObject root;
            root.insert(QStringLiteral("iconTheme"), QStringLiteral("Papirus"));
            root.insert(QStringLiteral("dark"), false);
            file.write(QJsonDocument(root).toJson(QJsonDocument::Indented));
        }
    }

    theme.loadConfig(configDir);
    applyThemePalette(app, theme);

    iconTheme.loadConfig(configDir);
    iconTheme.setUserIconDir(configDir + QStringLiteral("/icons"));

    // QML type names must start with an uppercase letter, so the singletons
    // are imported as Theme, IconTheme and App and read naturally in QML:
    // Theme.iconColor, IconTheme.url(...), App.homeDirectory.
    qmlRegisterSingletonInstance("Penguin.Core", 1, 0, "Theme", &theme);
    qmlRegisterSingletonInstance("Penguin.Core", 1, 0, "IconTheme", &iconTheme);
    qmlRegisterSingletonInstance("Penguin.Core", 1, 0, "App", &appCore);

#ifdef QT_DEBUG
    // The compiled-QML disk cache is keyed by qrc URL, not content, so QML
    // edits silently don't apply after a rebuild. Qt 6 debug builds do not
    // disable it automatically, and setting the "_qmlCacheDir" property to an
    // empty string actually FORCES the cache on. Disable it explicitly for
    // development builds only.
    qputenv("QML_DISABLE_DISK_CACHE", "1");
#endif

    QQmlApplicationEngine engine;

    // Test hook: PENGUIN_MODE=list starts in details view (used by offscreen
    // pixel verification, since real clicks are not available headless).
    const QString initialMode = qEnvironmentVariable("PENGUIN_MODE");
    if (!initialMode.isEmpty())
        engine.rootContext()->setContextProperty("PenguinInitialMode", initialMode);

    QObject::connect(&engine, &QQmlApplicationEngine::warnings,
                     [](const QList<QQmlError> &warnings) {
                         for (const auto &warning : warnings)
                             fprintf(stderr, "QML WARNING: %s\n",
                                     qPrintable(warning.toString()));
                     });
    engine.addImageProvider(QStringLiteral("penguin-icons"), iconTheme.imageProvider());
    engine.load(QUrl(QStringLiteral("qrc:/qml/Main.qml")));

    if (engine.rootObjects().isEmpty())
        return 1;

    const QString grabPath = qEnvironmentVariable("PENGUIN_GRAB");

    if (smokeTest) {
        // Pump the event loop long enough for the shell to come up, then exit.
        QTimer::singleShot(500, &app, &QCoreApplication::quit);
    }

#ifdef QT_DEBUG
    const int grabDelay = qEnvironmentVariableIsSet("PENGUIN_NAV_REPRO") ? 4000 : 1500;
    if (!grabPath.isEmpty()) {
        QTimer::singleShot(grabDelay, &app, [&app, &engine, grabPath] {
            if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first())) {
                window->requestActivate();
                const QImage image = window->grabWindow();
                image.save(grabPath);
            }
            QCoreApplication::quit();
        });
    }

    if (qEnvironmentVariableIsSet("PENGUIN_NAV_REPRO")) {
        QTimer::singleShot(400, &app, [&engine] {
            QObject *const root = engine.rootObjects().first();
            const QVariant v = root->property("currentPage");
            if (auto *page = v.value<QObject *>()) {
                QMetaObject::invokeMethod(page, "navigate",
                                          Q_ARG(QVariant, QVariant(QStringLiteral("/etc"))));
                QMetaObject::invokeMethod(page, "setZoom",
                                          Q_ARG(QVariant, QVariant(qEnvironmentVariable("PENGUIN_ZOOM", "130").toDouble())));
                if (auto *model = page->property("model").value<QObject *>())
                    model->setProperty("filter", qEnvironmentVariable("PENGUIN_FILTER", ""));
            }
        });
        QTimer::singleShot(3900, &app, [&engine] {
            QObject *const root = engine.rootObjects().first();
            const QVariant v = root->property("currentPage");
            if (auto *page = v.value<QObject *>()) {
                const QObject *model = page->property("model").value<QObject *>();
                fprintf(stderr, "REPRO: path=%s count=%d zoom=%.1f\n",
                        qPrintable(page->property("path").toString()),
                        model ? model->property("count").toInt() : -1,
                        page->property("zoom").toReal());
            }
        });
    }

    // Debug-only nav regression hook: exercises the exact double-click
    // navigation path (navigate()) plus tab open/close (currentPage refresh)
    // headlessly and exits non-zero on any failure.
    //   penguin --nav-test; echo $?
    if (app.arguments().contains(QStringLiteral("--nav-test"))) {
        bool ok = true;
        auto check = [&ok](bool cond, const QString &label) {
            if (!cond) {
                ok = false;
                fprintf(stderr, "NAV-TEST FAIL: %s\n", qPrintable(label));
            }
        };

        const auto step = [&app](int delay, std::function<void()> fn) {
            QTimer::singleShot(delay, &app, std::move(fn));
        };

        QObject *const root = engine.rootObjects().first();
        auto page = [root]() -> QObject * {
            const QVariant v = root->property("currentPage");
            return v.canConvert<QObject *>() ? v.value<QObject *>() : nullptr;
        };
        auto pInt = [](QObject *p, const char *name) { return p ? p->property(name).toInt() : -1; };
        auto pStr = [](QObject *p, const char *name) {
            return p ? p->property(name).toString() : QStringLiteral("<null>");
        };
        auto invoke = [](QObject *obj, const char *fn, const QVariant &arg = QVariant()) {
            if (arg.isValid())
                QMetaObject::invokeMethod(obj, fn, Q_ARG(QVariant, arg));
            else
                QMetaObject::invokeMethod(obj, fn);
        };

        QString home;
        step(600, [&] {
            home = pStr(page(), "path");
            fprintf(stderr, "NAV-TEST home=%s\n", qPrintable(home));
            check(!home.isEmpty(), "initial page missing");

            // Language icons must always resolve (to a bundled glyph in this
            // headless env, to the theme's logo on a themed system) and never
            // produce a blank placeholder.
            const QStringList probes = { "text-x-python", "text-x-javascript",
                                         "text-x-rust", "text-x-c++src",
                                         "text-x-yaml", "text-x-nix", "text-x-zig",
                                         "text-html", "application-json" };
            for (const QString &name : probes)
                check(!iconTheme.resolve(name).isEmpty(),
                      QStringLiteral("icon '%1' must resolve").arg(name));

            // Staleness: a fresh tab must yield a valid currentPage.
            invoke(root, "openTab");
            invoke(root, "openTab");
        });
        step(750, [&] {
            check(page() != nullptr, "currentPage null after openTab (staleness)");
            check(pInt(page(), "backCount") == 0, "fresh tab must start empty");
            invoke(page(), "navigate", QVariant(QStringLiteral("/")));
        });
        step(900, [&] {
            check(pStr(page(), "path") == QStringLiteral("/"), "navigate() must reach /");
            check(pInt(page(), "backCount") == 1, "navigate() must push history (back arrow)");
            invoke(page(), "goBack");
        });
        step(1050, [&] {
            check(pStr(page(), "path") == home, "goBack() must restore home");
            check(pInt(page(), "backCount") == 0, "goBack() must empty back stack");
            check(pInt(page(), "forwardCount") == 1, "goBack() must fill forward stack");
            invoke(page(), "goForward");
        });
        step(1200, [&] {
            check(pStr(page(), "path") == QStringLiteral("/"), "goForward() must return to /");
            check(pInt(page(), "forwardCount") == 0, "goForward() must empty forward stack");
            check(pInt(page(), "zoom") == 100, "default zoom must be 100");
            invoke(page(), "setZoom", QVariant(500));
            check(pInt(page(), "zoom") == 144, "setZoom must clamp high at 144");
            invoke(page(), "setZoom", QVariant(0));
            check(pInt(page(), "zoom") == 56, "setZoom must clamp low at 56");
            invoke(page(), "setZoom", QVariant(120));
            check(pInt(page(), "zoom") == 120, "setZoom must accept in-range zoom");
            invoke(root, "closeTab", QVariant(1));
        });
        step(1250, [&] {
            // Search filter: narrowing must reduce the row count and clearing
            // must restore it, all synchronously (no disk I/O on re-filter).
            QObject *m = page() ? page()->property("model").value<QObject *>() : nullptr;
            check(m != nullptr, "model missing for filter probe");
            if (m) {
                const int before = m->property("count").toInt();
                m->setProperty("filter", QVariant(QStringLiteral("etc")));
                check(m->property("count").toInt() < before,
                      "filter must narrow the directory listing");
                m->setProperty("filter", QVariant(QStringLiteral("")));
                check(m->property("count").toInt() == before,
                      "clearing the filter must restore the full listing");
            }
        });
        step(1350, [&] {
            check(page() != nullptr, "currentPage null after closeTab (staleness)");
            check(pStr(page(), "path") == QStringLiteral("/"),
                  "closeTab() must land back on the tab left behind");
            fprintf(stderr, ok ? "NAV-TEST PASS\n" : "NAV-TEST FAIL\n");
            QCoreApplication::exit(ok ? 0 : 1);
        });

        return app.exec();
    }
#endif

    return app.exec();
}
