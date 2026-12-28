#include "overlaycontroller.h"
#include "storagepaths.h"
#include <QSettings>
#include <QFileInfo>
#include <QQmlComponent>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTemporaryDir>
#include <QtTest>
#include <memory>

namespace walkinplace {

class WalkInPlaceTabControllerTest : public QObject {
    Q_OBJECT
    QTemporaryDir directory;
    std::unique_ptr<QSettings> settings;
    std::unique_ptr<WalkInPlaceTabController> controller;
    static inline WalkInPlaceTabController* activeController = nullptr;
    QByteArray oldDataHome;

    static QQuickItem* findItem(QQuickItem* root, const QString& name) {
        if (root->objectName() == name) return root;
        for (auto* child : root->childItems()) {
            if (auto* found = findItem(child, name)) return found;
        }
        return nullptr;
    }

    void addTracker(const char* serial, unsigned id) {
        auto device = std::make_shared<DeviceInfo>();
        device->serial = serial;
        device->deviceClass = vr::TrackedDeviceClass_GenericTracker;
        device->openvrId = id;
        controller->deviceInfos.push_back(device);
    }

    void addSixTrackers() {
        addTracker("human://WAIST", 1);
        addTracker("human://CHEST", 2);
        addTracker("human://RIGHT_KNEE", 3);
        addTracker("human://RIGHT_FOOT", 4);
        addTracker("human://LEFT_KNEE", 5);
        addTracker("human://LEFT_FOOT", 6);
    }

private slots:
    void initTestCase() {
        qmlRegisterSingletonType<OverlayController>("pottedmeat7.walkinplace", 1, 0,
            "OverlayController", [](QQmlEngine*, QJSEngine*) -> QObject* {
                auto* instance = OverlayController::getInstance();
                if (!instance) instance = OverlayController::createInstance(true, false);
                QQmlEngine::setObjectOwnership(instance, QQmlEngine::CppOwnership);
                return instance;
            });
        qmlRegisterSingletonType<WalkInPlaceTabController>("pottedmeat7.walkinplace", 1, 0,
            "WalkInPlaceTabController", [](QQmlEngine*, QJSEngine*) -> QObject* {
                QQmlEngine::setObjectOwnership(activeController, QQmlEngine::CppOwnership);
                return activeController;
            });
    }

    void init() {
        QVERIFY(directory.isValid());
        oldDataHome = qgetenv("XDG_DATA_HOME");
        qputenv("XDG_DATA_HOME", directory.filePath("model data").toUtf8());
        settings = std::make_unique<QSettings>(directory.filePath("settings.ini"), QSettings::IniFormat);
        settings->clear();
        OverlayController::setAppSettings(settings.get());
        controller = std::make_unique<WalkInPlaceTabController>();
        controller->initStage1();
        activeController = controller.get();
    }

    void cleanup() {
        activeController = nullptr;
        controller.reset();
        OverlayController::setAppSettings(nullptr);
        settings.reset();
        if (oldDataHome.isNull()) qunsetenv("XDG_DATA_HOME");
        else qputenv("XDG_DATA_HOME", oldDataHome);
    }

    void modelSaveListLoadAndDeleteUseNewDataDirectory() {
        const auto dataPath = storage::dataDirectory();
        QVERIFY(QDir().mkpath(dataPath));
        controller->addDataModel("storage-probe");
        controller->dataModel = arma::mat(10, 64, arma::fill::zeros);
        controller->completeTraining();
        const auto file = QDir(dataPath).filePath("storage-probe.csv");
        QVERIFY(QFileInfo::exists(file));
        QVERIFY(controller->getDataModelNames().contains("storage-probe.csv"));
        controller->loadDataModel();
        QVERIFY(controller->initializedDataModel);
        QCOMPARE(controller->dataModel.n_rows, arma::uword(10));
        QCOMPARE(controller->dataModel.n_cols, arma::uword(64));
        controller->deleteDataModel("storage-probe");
        QVERIFY(!QFileInfo::exists(file));
        QVERIFY(!controller->getDataModelNames().contains("storage-probe.csv"));
    }

    void wipDefaultsOnAndExplicitSavedOffIsRespected() {
        QVERIFY(controller->isWIPEnabled());
        settings->setValue("walkInPlaceSettings/walkInPlaceProfiles/size", 1);
        settings->setValue("walkInPlaceSettings/walkInPlaceProfiles/1/profileName", "default");
        controller->reloadProfiles();
        controller->applyProfile(0);
        QVERIFY(controller->isWIPEnabled());
        settings->setValue("walkInPlaceSettings/walkInPlaceProfiles/1/wipEnabled", false);
        controller->reloadProfiles();
        controller->applyProfile(0);
        QVERIFY(!controller->isWIPEnabled());
    }

    void mainPageWipCheckboxAcceptsActualMouseClicks() {
        QQmlEngine engine;
        engine.rootContext()->setContextProperty("applicationVersion", "test");
        QQmlComponent component(&engine);
        component.setData(R"(
            import QtQuick 2.7
            import "."
            Rectangle {
                width: 1800; height: 1000
                SystemPalette { id: myPalette }
                MainConfPage { width: 1800; height: 1000 }
            }
        )", QUrl::fromLocalFile(QString(QML_SOURCE_DIR) + "/main-page-test.qml"));
        QQuickWindow window;
        std::unique_ptr<QObject> root(component.create());
        QVERIFY2(root, qPrintable(component.errorString()));
        auto* item = qobject_cast<QQuickItem*>(root.get());
        item->setParentItem(window.contentItem());
        window.resize(1800, 1000);
        window.show();
        QVERIFY(QTest::qWaitForWindowExposed(&window));
        auto* button = findItem(item, "wipEnableToggle");
        QVERIFY(button);
        QTRY_VERIFY(button->width() > 0 && button->height() > 0);
        QVERIFY(button->isEnabled());
        QVERIFY(button->property("checked").toBool());
        const auto point = button->mapToScene(QPointF(button->width() / 2, button->height() / 2)).toPoint();
        QTest::mouseClick(&window, Qt::LeftButton, Qt::NoModifier, point);
        QTRY_VERIFY(!controller->isWIPEnabled());
        QTest::mouseClick(&window, Qt::LeftButton, Qt::NoModifier, point);
        QTRY_VERIFY(controller->isWIPEnabled());
        window.hide();
    }

    void allSixTrackersHaveNamedChoices() {
        addSixTrackers();
        const auto choices = controller->getDeviceChoices(3);
        QCOMPARE(choices.size(), 6);
        QCOMPARE(choices[5].toMap().value("classIndex").toInt(), 5);
        QCOMPARE(choices[5].toMap().value("serial").toString(), QString("human://LEFT_FOOT"));
        QVERIFY(choices[5].toMap().value("label").toString().contains("LEFT FOOT"));
    }

    void selectionIsIdempotentAndLimitedToTwoPerRole() {
        addSixTrackers();
        controller->enableDevice(3, 3, true, 1);
        controller->enableDevice(3, 3, true, 1);
        controller->enableDevice(3, 5, true, 1);
        controller->enableDevice(3, 0, true, 1);
        QVERIFY(controller->getDeviceEnabled(3, 3, 1));
        QVERIFY(controller->getDeviceEnabled(3, 5, 1));
        QVERIFY(!controller->getDeviceEnabled(3, 0, 1));
        QCOMPARE(controller->tracker1ID, uint64_t(4));
        QCOMPARE(controller->tracker2ID, uint64_t(6));
    }

    void disablingFirstKeepsSecondWithoutPhantomFlags() {
        addSixTrackers();
        controller->enableDevice(3, 3, true, 1);
        controller->enableDevice(3, 5, true, 1);
        controller->enableDevice(3, 3, false, 1);
        QVERIFY(!controller->getDeviceEnabled(3, 3, 1));
        QVERIFY(controller->getDeviceEnabled(3, 5, 1));
        QCOMPARE(controller->tracker1ID, uint64_t(6));
        QCOMPARE(controller->tracker2ID, uint64_t(vr::k_unTrackedDeviceIndexInvalid));
        controller->enableDevice(3, 0, true, 1);
        QVERIFY(controller->getDeviceEnabled(3, 0, 1));
    }

    void invalidSelectionsDoNotQueueAnInvalidDevice() {
        addSixTrackers();
        controller->enableDevice(3, -1, true, 1);
        controller->enableDevice(3, 99, true, 1);
        controller->enableDevice(3, 0, true, 99);
        QVERIFY(controller->identifyDeviceQ.empty());
    }

    void profileRoundTripKeepsSixthTrackerAndBothRoles() {
        addSixTrackers();
        for (int mode = 0; mode < 2; ++mode) {
            controller->enableDevice(3, 3, true, mode);
            controller->enableDevice(3, 5, true, mode);
        }
        controller->addProfile("feet");
        QCOMPARE(controller->walkInPlaceProfiles[0].trkr2Idx, 5);
        QCOMPARE(controller->walkInPlaceProfiles[0].cntrl2Serial, std::string("human://LEFT_FOOT"));
        controller->reloadProfiles();
        controller->applyProfile(0);
        for (int mode = 0; mode < 2; ++mode) {
            QVERIFY(controller->getDeviceEnabled(3, 3, mode));
            QVERIFY(controller->getDeviceEnabled(3, 5, mode));
        }
        QVERIFY(controller->isWIPEnabled());
    }

    void serialsSurviveReorderingAndLateDiscovery() {
        addSixTrackers();
        for (int mode = 0; mode < 2; ++mode) {
            controller->enableDevice(3, 3, true, mode);
            controller->enableDevice(3, 5, true, mode);
        }
        controller->addProfile("feet");
        controller->deviceInfos.clear();
        controller->applyProfile(0);
        addTracker("human://LEFT_FOOT", 12);
        addTracker("human://WAIST", 11);
        addTracker("human://RIGHT_FOOT", 13);
        controller->restoreProfileDevices();
        QVERIFY(controller->getDeviceEnabled(3, 0, 1));
        QVERIFY(controller->getDeviceEnabled(3, 2, 1));
        QVERIFY(!controller->getDeviceEnabled(3, 1, 1));
        QCOMPARE(controller->controller1ID, uint64_t(13));
        QCOMPARE(controller->tracker2ID, uint64_t(12));
    }

    void legacyIndexOnlyProfilesStillLoad() {
        addSixTrackers();
        settings->setValue("walkInPlaceSettings/walkInPlaceProfiles/size", 1);
        settings->setValue("walkInPlaceSettings/walkInPlaceProfiles/1/profileName", "legacy");
        settings->setValue("walkInPlaceSettings/walkInPlaceProfiles/1/trkr1Idx", 3);
        settings->setValue("walkInPlaceSettings/walkInPlaceProfiles/1/trkr2Idx", 5);
        controller->reloadProfiles();
        controller->applyProfile(0);
        QVERIFY(controller->getDeviceEnabled(3, 3, 1));
        QVERIFY(controller->getDeviceEnabled(3, 5, 1));
    }

    void missingSerialDoesNotSelectAnotherBodyAtOldIndex() {
        addSixTrackers();
        controller->enableDevice(3, 5, true, 1);
        controller->addProfile("feet");
        controller->deviceInfos[5]->serial = "human://CHEST_REPLACEMENT";
        controller->applyProfile(0);
        QVERIFY(!controller->getDeviceEnabled(3, 5, 1));
        QCOMPARE(controller->tracker1ID, uint64_t(vr::k_unTrackedDeviceIndexInvalid));
    }

    void manualSelectionCancelsPendingProfileRestore() {
        addSixTrackers();
        controller->enableDevice(3, 5, true, 1);
        controller->addProfile("feet");
        controller->applyProfile(0);
        controller->enableDevice(3, 5, false, 1);
        controller->restoreProfileDevices();
        QVERIFY(!controller->getDeviceEnabled(3, 5, 1));
    }

    void qmlChoicesSelectSixthTrackerWithoutRefreshSideEffects() {
        addSixTrackers();
        QQmlEngine engine;
        QQmlComponent component(&engine);
        component.setData(R"(
            import QtQuick 2.7
            import QtQuick.Controls 2.0
            import QtQuick.Layouts 1.3
            import "."
            Rectangle {
                width: 1800; height: 1000
                SystemPalette { id: myPalette }
                DeviceSelectionGroup {
                    objectName: "selectionGroup"
                    width: 1500
                    deviceClass: 3
                    trackingMode: 1
                }
            }
        )", QUrl::fromLocalFile(QString(QML_SOURCE_DIR) + "/selection-test.qml"));
        std::unique_ptr<QObject> root(component.create());
        QVERIFY2(root, qPrintable(component.errorString()));
        auto* group = root->findChild<QObject*>("selectionGroup");
        QVERIFY(group);
        auto* button = findItem(qobject_cast<QQuickItem*>(root.get()), "deviceChoice_5");
        QVERIFY(button);
        QVERIFY(button->property("text").toString().contains("LEFT FOOT"));
        button->setProperty("checked", true);
        QVERIFY(QMetaObject::invokeMethod(button, "clicked"));
        QVERIFY(controller->getDeviceEnabled(3, 5, 1));
        controller->enableDevice(3, 5, false, 1);
        QVERIFY(QMetaObject::invokeMethod(group, "refresh"));
        QVERIFY(!button->property("checked").toBool());
        QVERIFY(!controller->getDeviceEnabled(3, 5, 1));
    }

    void unknownSerialsKeepDistinctIndexFallbacks() {
        addTracker("<unknown serial>", 10);
        addTracker("<unknown serial>", 11);
        controller->enableDevice(3, 0, true, 1);
        controller->enableDevice(3, 1, true, 1);
        controller->addProfile("unknown");
        QVERIFY(controller->walkInPlaceProfiles[0].trkr1Serial.empty());
        QVERIFY(controller->walkInPlaceProfiles[0].trkr2Serial.empty());
        controller->applyProfile(0);
        QCOMPARE(controller->tracker1ID, uint64_t(10));
        QCOMPARE(controller->tracker2ID, uint64_t(11));
    }

    void trackedDevicesPageLoadsAllSixTrackers() {
        addSixTrackers();
        QQmlEngine engine;
        QQmlComponent component(&engine);
        component.setData(R"(
            import QtQuick 2.7
            import "."
            Rectangle {
                width: 1800; height: 1000
                SystemPalette { id: myPalette }
                DisableDevicePage { width: 1800; height: 1000 }
            }
        )", QUrl::fromLocalFile(QString(QML_SOURCE_DIR) + "/page-test.qml"));
        std::unique_ptr<QObject> root(component.create());
        QVERIFY2(root, qPrintable(component.errorString()));
        QVERIFY(findItem(qobject_cast<QQuickItem*>(root.get()), "deviceChoice_5"));
    }

    void resavingClearedSelectionDoesNotKeepOldFeet() {
        addSixTrackers();
        controller->enableDevice(3, 5, true, 1);
        controller->addProfile("feet");
        controller->enableDevice(3, 5, false, 1);
        controller->addProfile("feet");
        QCOMPARE(controller->walkInPlaceProfiles[0].trkr1Idx, -1);
        QVERIFY(controller->walkInPlaceProfiles[0].trkr1Serial.empty());
    }
};
}

QTEST_MAIN(walkinplace::WalkInPlaceTabControllerTest)
#include "tracker-selection.moc"
