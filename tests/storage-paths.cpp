#include "storagepaths.h"
#include <QFileInfo>
#include <QSettings>
#include <QTemporaryDir>
#include <QtTest>

class StoragePathsTest : public QObject {
    Q_OBJECT
    QTemporaryDir directory;
    QByteArray oldConfig;
    QByteArray oldData;

private slots:
    void init() {
        QVERIFY(directory.isValid());
        oldConfig = qgetenv("XDG_CONFIG_HOME");
        oldData = qgetenv("XDG_DATA_HOME");
        qputenv("XDG_CONFIG_HOME", directory.filePath("config with spaces").toUtf8());
        qputenv("XDG_DATA_HOME", directory.filePath("data with spaces").toUtf8());
    }

    void cleanup() {
        if (oldConfig.isNull()) qunsetenv("XDG_CONFIG_HOME");
        else qputenv("XDG_CONFIG_HOME", oldConfig);
        if (oldData.isNull()) qunsetenv("XDG_DATA_HOME");
        else qputenv("XDG_DATA_HOME", oldData);
    }

    void usesRequestedDefaultLocations() {
        qunsetenv("XDG_CONFIG_HOME");
        qunsetenv("XDG_DATA_HOME");
        QCOMPARE(walkinplace::storage::settingsFilePath(),
                 QDir::homePath() + "/.config/OpenVRWalkInPlace/OpenVRWalkInPlace.ini");
        QCOMPARE(walkinplace::storage::dataDirectory(),
                 QDir::homePath() + "/.local/share/OpenVRWalkInPlace");
    }

    void respectsXdgOverridesWithoutOrganizationPrefix() {
        QCOMPARE(walkinplace::storage::settingsFilePath(),
                 directory.filePath("config with spaces/OpenVRWalkInPlace/OpenVRWalkInPlace.ini"));
        QCOMPARE(walkinplace::storage::dataDirectory(),
                 directory.filePath("data with spaces/OpenVRWalkInPlace"));
        QVERIFY(!walkinplace::storage::dataDirectory().contains("pottedmeat7"));
    }

    void settingsRoundTripUsesExactIniPath() {
        const auto path = walkinplace::storage::settingsFilePath();
        {
            QSettings settings(path, QSettings::IniFormat);
            settings.setValue("walkInPlaceSettings/probe", 42);
            settings.sync();
            QCOMPARE(settings.status(), QSettings::NoError);
        }
        QVERIFY(QFileInfo::exists(path));
        QSettings settings(path, QSettings::IniFormat);
        QCOMPARE(settings.value("walkInPlaceSettings/probe").toInt(), 42);
    }
};

QTEST_GUILESS_MAIN(StoragePathsTest)
#include "storage-paths.moc"
