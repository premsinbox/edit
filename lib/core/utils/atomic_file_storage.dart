import 'dart:convert';
import 'dart:io';

class AtomicFileStorage {
  const AtomicFileStorage();

  Future<void> writeJson(File file, Object data) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    final bak = File('${file.path}.bak');
    if (await file.exists()) {
      await file.copy(bak.path);
    }
    await tmp.writeAsString(
      const JsonEncoder.withIndent('  ').convert(data),
      flush: true,
    );
    if (await file.exists()) {
      await file.delete();
    }
    await tmp.rename(file.path);
  }

  Future<Map<String, dynamic>?> readJsonMap(File file) async {
    final source = await file.exists() ? file : File('${file.path}.bak');
    if (!await source.exists()) {
      return null;
    }
    final decoded = jsonDecode(await source.readAsString());
    return decoded is Map<String, dynamic> ? decoded : null;
  }
}
