#include <QCoreApplication>
#include <QSettings>
#include <iostream>

int main(int argc, char** argv) {
    QCoreApplication app(argc, argv);
    if (argc != 3) return 2;
    QSettings settings(QString::fromLocal8Bit(argv[1]), QSettings::IniFormat);
    settings.beginGroup("walkInPlaceSettings");
    if (settings.beginReadArray("walkInPlaceProfiles") != 1) return 1;
    settings.setArrayIndex(0);
    if (settings.value("profileName").toString() != "default"
        || settings.value("gameType").toInt() != QString::fromLocal8Bit(argv[2]).toInt()
        || settings.value("wipEnabled", true).toBool()
        || settings.value("trkr2Serial").toString() != "human://LEFT_FOOT") return 1;
    settings.endArray();
    settings.endGroup();
    if (settings.status() != QSettings::NoError) return 1;
    std::cout << "QSettings reads the Nix-generated profile correctly\n";
}
