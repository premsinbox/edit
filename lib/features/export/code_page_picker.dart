import '../../domain/entities/project.dart';
import 'page_picker.dart';

Future<Set<String>?> openCodePagePicker(
  Project project,
  Set<String> selected,
) async {
  final rows = project.activeRows, capacity = project.codeLayout.capacity;
  if (capacity < 1 || rows.isEmpty) return null;
  final groups = <List<Recipient>>[];
  for (var i = 0; i < rows.length; i += capacity) {
    groups.add(rows.sublist(i, (i + capacity).clamp(0, rows.length)));
  }
  final proxies = [
    for (var i = 0; i < groups.length; i++)
      Recipient(
        id: 'print-$i',
        cells: {
          'Page':
              'Page ${i + 1} · ${groups[i].length} code${groups[i].length == 1 ? '' : 's'}',
        },
      ),
  ];
  final chosen = await openPagePicker(proxies, {
    for (var i = 0; i < groups.length; i++)
      if (groups[i].every((r) => selected.contains(r.id))) 'print-$i',
  }, title: 'Choose print pages');
  if (chosen == null) return null;
  return {
    for (var i = 0; i < groups.length; i++)
      if (chosen.contains('print-$i')) ...groups[i].map((r) => r.id),
  };
}
