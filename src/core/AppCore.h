#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>

// Application-level facade: home/config locations, standard directories and
// storage volumes. Shared as the "app" QML singleton. Later increments add
// command registry, plugin manager and Lua bindings here.
class AppCore : public QObject
{
    Q_OBJECT

    Q_PROPERTY(QString homeDirectory READ homeDirectory CONSTANT)
    Q_PROPERTY(QString rootDirectory READ rootDirectory CONSTANT)
    Q_PROPERTY(QString configDirectory READ configDirectory CONSTANT)
    Q_PROPERTY(QString applicationVersion READ applicationVersion CONSTANT)

public:
    explicit AppCore(QObject *parent = nullptr);

    QString homeDirectory() const;
    QString rootDirectory() const { return QStringLiteral("/"); }
    QString configDirectory() const;
    QString applicationVersion() const;

    Q_INVOKABLE QVariantList standardDirectories() const;
    Q_INVOKABLE QVariantList drives() const;
    Q_INVOKABLE QString formatSize(qint64 bytes) const;
    Q_INVOKABLE QString cleanPath(const QString &path) const;
    Q_INVOKABLE void openPath(const QString &path) const;
};
