/// The names an address gives a page: [pattern] is the page's own ('rooms/:id'),
/// [path] the parts of the address. Null when the address is another page's.
/// A part written ':name(.+)' comes last and takes all that is left.
Map<String, String>? matchAddress(String pattern, List<String> path) {
  final parts = pattern.split('/');
  final rest = parts.last.startsWith(':') && parts.last.endsWith('(.+)');
  if (rest ? path.length < parts.length : path.length != parts.length) return null;
  final names = <String, String>{};
  for (final (i, part) in parts.indexed) {
    if (rest && i == parts.length - 1) {
      names[part.substring(1, part.length - '(.+)'.length)] = path.skip(i).join('/');
    } else if (part.startsWith(':')) {
      names[part.substring(1)] = path[i];
    } else if (part != path[i]) {
      return null;
    }
  }
  return names;
}
