#include <openvr.h>
#include <iostream>

// A short-lived readiness probe for the SteamVR autostart wrapper. Do not open
// Qt dialogs or claim the real application's app key while the HMD is offline.
int main() {
    vr::EVRInitError error = vr::VRInitError_None;
    vr::VR_Init(&error, vr::VRApplication_Overlay);
    vr::VR_Shutdown();
    switch (error) {
    case vr::VRInitError_None:
        return 0;
    case vr::VRInitError_Init_HmdNotFound:
    case vr::VRInitError_Init_HmdNotFoundPresenceFailed:
    case vr::VRInitError_Driver_WirelessHmdNotConnected:
    case vr::VRInitError_IPC_ServerInitFailed:
    case vr::VRInitError_IPC_CompositorInitFailed:
    case vr::VRInitError_IPC_CompositorConnectFailed:
    case vr::VRInitError_IPC_NamespaceUnavailable:
    case vr::VRInitError_IPC_ConnectFailed:
    case vr::VRInitError_IPC_ConnectFailedAfterMultipleAttempts:
    case vr::VRInitError_IPC_ConnectFailedAfterTargetExited:
        return 75; // Retry while SteamVR is still running.
    default:
        std::cerr << "WalkInPlace runtime probe failed: " << static_cast<int>(error) << '\n';
        return 1;
    }
}
