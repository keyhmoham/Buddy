import '../features/calls/presentation/call_overlay.dart' show loadIncomingCallScreen;
import '../features/chats/presentation/chat_page.dart' show loadChatScreens;
import '../features/gadgets/presentation/gadgets_panel.dart' show loadGadgetViews;
import '../features/settings/presentation/settings_entry.dart' show loadSettings;
import '../features/workspace/presentation/workspace_entry.dart' show loadWorkspace;
import '../shared/theme_slots/theme_slot_host.dart' show loadThemeSurfaces;
import 'router/app_router.dart' show loadPlatformHome;
import 'router/over_pages.dart' show loadOverPages;

/// Loads every library the app defers (the workspace desk and its surfaces,
/// the pages that open over a place, the settings, a direct chat's calls and
/// desk, theme surfaces, gadget views, a platform's home), each
/// through its own [DeferredLoader]: to warm them up ahead of use, or, in
/// tests, to load them once before any test runs (a deferred load awaited
/// inside one test's fake-async zone would not complete in the next).
Future<void> loadDeferredLibraries() async {
  await Future.wait([
    loadWorkspace(),
    loadOverPages(),
    loadSettings(),
    loadChatScreens(),
    loadIncomingCallScreen(),
    loadThemeSurfaces(),
    loadGadgetViews(),
    loadPlatformHome(),
  ]);
}
