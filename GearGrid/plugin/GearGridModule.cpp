// GearGridModule.cpp - the whole native side of GearGrid. Everything else (the hook, the
// renderer, the shared texture cache, the Lua API) is nui, compiled in from plugin/nui.
#include <windows.h>

#include "host.hpp"

namespace {
// name: what nui's status() reports for this addon (15 characters at most); version: nui.version().
nui::HostConfig const kConfig {"geargrid", "0.1"};
}  // namespace

BOOL WINAPI DllMain(HINSTANCE, DWORD reason, LPVOID) {
    // host_detach() touches no Direct3D, takes no lock and waits on nothing, so it is safe here.
    if (reason == DLL_PROCESS_DETACH) nui::host_detach();
    return TRUE;
}

extern "C" __declspec(dllexport) int __cdecl luaopen__geargrid(lua_State* L) {
    return nui::host_open(L, kConfig);
}
