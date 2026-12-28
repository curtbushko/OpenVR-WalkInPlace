#pragma once

#include <QDir>
#include <QSettings>
#include <QStandardPaths>
#include <QString>

namespace walkinplace {
namespace storage {

inline QString settingsFilePath() {
#ifdef Q_OS_LINUX
    return QDir(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation))
        .filePath("OpenVRWalkInPlace/OpenVRWalkInPlace.ini");
#else
    QSettings settings(QSettings::IniFormat, QSettings::UserScope,
                       "pottedmeat7", "OpenVRWalkInPlace");
    return settings.fileName();
#endif
}

inline QString dataDirectory() {
#ifdef Q_OS_LINUX
    return QDir(QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation))
        .filePath("OpenVRWalkInPlace");
#else
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
#endif
}

} // namespace storage
} // namespace walkinplace
