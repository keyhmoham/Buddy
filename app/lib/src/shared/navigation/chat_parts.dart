import 'package:flutter/widgets.dart';

/// What of a chat's page is on a screen that has no room for both.
enum ChatSurface { desk, chat }

/// The tabs of the library of a chat or a space, by their names in an address
/// and in the order the library has them.
const libraryTabs = [
  'rooms',
  'agents',
  'apps',
  'docs',
  'links',
  'gifs',
  'media',
  'audio',
  'files',
  'computer',
  'memory',
  'previews',
];

/// The part of a chat's page that its address names.
@immutable
class ChatPart {
  const ChatPart({this.surface, this.library = ''});

  /// Null for the one the page opens on.
  final ChatSurface? surface;

  /// The tab of the library, which is open over the page; '' when it is closed.
  final String library;

  /// What the address has for it after that of the page. [chat] is what the
  /// conversation is called there.
  List<String> path({String chat = 'chat'}) => [
    if (library.isNotEmpty) ...[
      'library',
      library,
    ] else
      ?switch (surface) {
        ChatSurface.desk => 'desk',
        ChatSurface.chat => chat,
        null => null,
      },
  ];

  @override
  bool operator ==(Object other) => other is ChatPart && other.surface == surface && other.library == library;

  @override
  int get hashCode => Object.hash(surface, library);
}

/// Tells the chat's page inside which part of it the address names, and hears
/// from the page when the person goes to another. A chat without an address of
/// its own, as the assistant beside Explore, has none around it.
class ChatPartScope extends InheritedWidget {
  const ChatPartScope({super.key, required this.part, required this.onMoved, required super.child});

  final ChatPart part;
  final ValueChanged<ChatPart> onMoved;

  @override
  bool updateShouldNotify(ChatPartScope old) => part != old.part;
}

/// Which part of a chat's page is shown: its chat or its desk, and whether its
/// library is open over them, on which tab. The page owns one, and calls
/// [follow] when its dependencies change.
class ChatParts extends ChangeNotifier {
  ChatParts({required int tab}) : _tab = tab;

  ChatSurface? _surface;
  int _tab;
  bool _libraryOpen = false;

  BuildContext? _page;
  ChatPart? _named;

  /// Null for the one the page opens on.
  ChatSurface? get surface => _surface;

  /// The tab of the library, by its place in [libraryTabs].
  int get tab => _tab;
  bool get libraryOpen => _libraryOpen;

  ChatPart get part => ChatPart(surface: _surface, library: _libraryOpen ? libraryTabs[_tab] : '');

  /// Shows what the address around [page] names, now and whenever it changes.
  void follow(BuildContext page) {
    _page = page;
    final named = page.dependOnInheritedWidgetOfExactType<ChatPartScope>()?.part;
    if (named == null || named == _named) return;
    _named = named;
    if (named == part) return;
    final tab = libraryTabs.indexOf(named.library);
    _libraryOpen = named.library.isNotEmpty;
    if (tab >= 0) _tab = tab;
    // The library is over the one that was shown.
    if (!_libraryOpen) _surface = named.surface;
    notifyListeners();
  }

  void show(ChatSurface? surface) {
    if (surface == _surface) return;
    _surface = surface;
    _moved();
  }

  void openLibrary({required bool open}) {
    if (open == _libraryOpen) return;
    _libraryOpen = open;
    _moved();
  }

  void pickTab(int tab) {
    if (tab == _tab) return;
    _tab = tab;
    _moved();
  }

  void _moved() {
    notifyListeners();
    final page = _page;
    if (page == null || !page.mounted) return;
    page.getInheritedWidgetOfExactType<ChatPartScope>()?.onMoved(part);
  }
}
