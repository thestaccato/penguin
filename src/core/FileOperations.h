#pragma once

#include <QObject>
#include <QStringList>

#include <functional>

// Background file operations: clipboard (cut/copy/paste), copy, move, trash,
// permanent delete, rename and new-folder. Heavy I/O runs on a worker thread
// (QtConcurrent) so the UI never blocks; completion and failure are signalled
// back on the GUI thread. Shared as the "FileOps" QML singleton.
class FileOperations : public QObject
{
    Q_OBJECT

    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool clipboardCut READ clipboardCut NOTIFY clipboardChanged)
    Q_PROPERTY(int clipboardCount READ clipboardCount NOTIFY clipboardChanged)

public:
    explicit FileOperations(QObject *parent = nullptr);

    bool busy() const { return m_busy; }
    bool clipboardCut() const { return m_clipboardCut; }
    int clipboardCount() const { return m_clipboard.size(); }

    // Clipboard -------------------------------------------------------------
    Q_INVOKABLE void copyToClipboard(const QStringList &paths, bool cut);
    Q_INVOKABLE void clearClipboard();
    Q_INVOKABLE bool clipboardContains(const QString &path) const;
    Q_INVOKABLE void copyTextToClipboard(const QString &text) const;

    // Operations (async; the UI reloads its models on finished()) ----------
    Q_INVOKABLE void copy(const QStringList &sources, const QString &targetDir);
    Q_INVOKABLE void move(const QStringList &sources, const QString &targetDir);
    Q_INVOKABLE void copyOrMove(const QStringList &sources, const QString &targetDir);
    Q_INVOKABLE void pasteClipboard(const QString &targetDir);
    Q_INVOKABLE void trash(const QStringList &paths);
    Q_INVOKABLE void deletePermanently(const QStringList &paths);

    // Synchronous helpers ---------------------------------------------------
    Q_INVOKABLE QString newFolder(const QString &parentDir);
    Q_INVOKABLE bool rename(const QString &path, const QString &newName);

signals:
    void busyChanged();
    void clipboardChanged();
    void finished();
    void failed(const QString &error);

private:
    void runAsync(const std::function<void(QStringList &errors)> &worker);

    static bool sameDevice(const QString &a, const QString &b);
    static QString uniqueName(const QString &dir, const QString &name);
    static bool targetInsideSource(const QString &source, const QString &targetDir);
    static bool copyRecursively(const QString &src, const QString &dst);
    static bool removeRecursively(const QString &path);
    static bool moveItem(const QString &src, const QString &dst);
    static bool moveToTrash(const QString &path, QString *error);

    bool m_busy = false;
    QStringList m_clipboard;
    bool m_clipboardCut = false;
};
