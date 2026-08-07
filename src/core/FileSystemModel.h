#pragma once

#include <QAbstractListModel>
#include <QDateTime>
#include <QFileDevice>
#include <QString>
#include <QVector>

#include <atomic>

struct FileEntry
{
    QString name;
    QString path;
    qint64 size = 0;
    QDateTime modified;
    bool isDir = false;
    bool isSymlink = false;
    QString permissions;
    QString mimeType;
    QString iconName;
};

// Directory listing model. Loading happens on a worker thread (QtConcurrent)
// and is guarded by a generation counter so that stale results from an
// outdated request are discarded. The UI thread never does I/O.
class FileSystemModel : public QAbstractListModel
{
    Q_OBJECT

    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY pathChanged)
    Q_PROPERTY(QString filter READ filter WRITE setFilter NOTIFY filterChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(bool canGoUp READ canGoUp NOTIFY pathChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    enum Roles {
        NameRole = Qt::UserRole + 1,
        PathRole,
        SizeRole,
        ModifiedRole,
        IsDirRole,
        IsSymlinkRole,
        PermissionsRole,
        MimeTypeRole,
        IconNameRole,
    };
    Q_ENUM(Roles)

    explicit FileSystemModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString path() const { return m_path; }
    void setPath(const QString &path);

    // Case-insensitive substring filter applied to entry names. Empty string
    // disables filtering. Re-filtering never hits the disk.
    QString filter() const { return m_filter; }
    void setFilter(const QString &filter);

    bool loading() const { return m_loading; }
    bool canGoUp() const;
    int count() const { return m_visible.size(); }

    Q_INVOKABLE void reload();
    Q_INVOKABLE void goUp();
    Q_INVOKABLE QString filePathAt(int row) const;
    Q_INVOKABLE QString fileNameAt(int row) const;
    Q_INVOKABLE bool isDirectoryAt(int row) const;
    Q_INVOKABLE qint64 sizeAt(int row) const;
    Q_INVOKABLE int indexOfPath(const QString &path) const;
    Q_INVOKABLE void openIndex(int row);

signals:
    void pathChanged();
    void filterChanged();
    void loadingChanged();
    void countChanged();
    void navigationRequested(const QString &path);

private:
    static QVector<FileEntry> readDirectory(const QString &path);
    static QString permissionsString(QFileDevice::Permissions perms);
    static QString iconNameFor(const FileEntry &entry);

    void scheduleLoad(const QString &path);
    void rebuildVisible();

    QString m_path;
    QString m_filter;
    bool m_loading = false;
    QVector<FileEntry> m_entries;
    QVector<int> m_visible;
    std::atomic<int> m_generation{0};
};
