// Starts the blur in KDE's system apps and for the desktop's menus, and does nothing in any other program.
#include <QCoreApplication>
#include <QFileInfo>
#include <QGenericPlugin>
#include <QLibrary>
#include <QStringList>

class Gate : public QGenericPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QGenericPluginFactoryInterface_iid FILE "santaurablur.json")
public:
    // Qt passes on what follows the colon in QT_QPA_GENERIC_PLUGINS: the folder with our files.
    QObject *create(const QString &, const QString &folder) override
    {
        // Info Center is System Settings under another name.
        static const QStringList apps{QStringLiteral("dolphin"),
                                      QStringLiteral("systemsettings"),
                                      QStringLiteral("plasma-discover"),
                                      QStringLiteral("plasma-systemmonitor")};
        const QString app = QFileInfo(QCoreApplication::applicationFilePath()).fileName();
        const char *part = apps.contains(app) ? "santaura_blur" : app == QLatin1String("plasmashell") ? "santaura_menus" : nullptr;
        if (part) {
            using Start = QObject *(*)(const QString &);
            if (const auto start = reinterpret_cast<Start>(QLibrary::resolve(folder + QStringLiteral("/window.so"), part))) {
                return start(folder);
            }
        }
        return new QObject; // Qt prints a warning when it gets nothing
    }
};

#include "gate.moc"
