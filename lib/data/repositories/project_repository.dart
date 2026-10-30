import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:drift/drift.dart' show Variable;
import 'package:archive/archive.dart';
import '../../domain/entities/project.dart';
import '../database/app_database.dart';
import '../services/app_settings.dart';
import '../../core/utils/font_catalog.dart';

class ProjectRepository {
  ProjectRepository(this.db, this.root);
  final AppDatabase db;
  final Directory root;
  Future<List<Project>> all() async {
    final projects = await db.transaction(() async {
      final records =
          await db.customSelect('SELECT payload FROM projects').get();
      final result = <Project>[];
      for (final record in records) {
        final json = jsonDecode(record.read<String>('payload')) as Json;
        for (final table in ['images', 'recipients', 'layers', 'overrides']) {
          final records =
              await db
                  .customSelect(
                    'SELECT payload FROM $table WHERE project_id=? ORDER BY rowid',
                    variables: [Variable<String>(json['id'])],
                  )
                  .get();
          final values =
              records
                  .map((r) => jsonDecode(r.read<String>('payload')) as Json)
                  .toList();
          json[table == 'recipients' ? 'rows' : table] =
              table == 'overrides'
                  ? {for (final v in values) v['id']: v['diff']}
                  : values;
        }
        result.add(Project.fromJson(json));
      }
      return result;
    });
    for (final project
        in projects
            .where(
              (p) =>
                  p.trashed != null &&
                  DateTime.now().difference(p.trashed!).inDays >= 30,
            )
            .toList()) {
      await remove(project.id);
      projects.remove(project);
    }
    projects.sort((a, b) => b.edited.compareTo(a.edited));
    return projects;
  }

  Future<void> save(Project project) => db.transaction(() async {
    final json =
        project.toJson()
          ..remove('images')
          ..remove('rows')
          ..remove('layers')
          ..remove('overrides');
    await db.customStatement(
      'INSERT OR REPLACE INTO projects(id,payload) VALUES (?,?)',
      [project.id, jsonEncode(json)],
    );
    for (final table in ['images', 'recipients', 'layers', 'overrides']) {
      await db.customStatement('DELETE FROM $table WHERE project_id=?', [
        project.id,
      ]);
      final values = switch (table) {
        'images' => project.images.map((e) => e.toJson()),
        'recipients' => project.rows.map((e) => e.toJson()),
        'layers' => project.layers.map((e) => e.toJson()),
        _ => project.overrides.entries.map(
          (e) => <String, dynamic>{'id': e.key, 'diff': e.value},
        ),
      };
      final iterator = values.iterator;
      var remaining = true;
      while (remaining) {
        await db.batch((batch) {
          for (var count = 0; count < 200; count++) {
            if (!iterator.moveNext()) {
              remaining = false;
              break;
            }
            final value = iterator.current;
            batch.customStatement(
              'INSERT INTO $table(project_id,id,payload) VALUES (?,?,?)',
              [project.id, value['id'], jsonEncode(value)],
            );
          }
        });
      }
    }
  });
  Future<void> remove(String id) => db.transaction(() async {
    for (final table in [
      'projects',
      'images',
      'recipients',
      'layers',
      'overrides',
    ]) {
      await db.customStatement(
        'DELETE FROM $table WHERE ${table == 'projects' ? 'id' : 'project_id'}=?',
        [id],
      );
    }
  });
  Future<String> importAsset(String source) async {
    final dir = await Directory(
      p.join(root.path, 'assets'),
    ).create(recursive: true);
    final dest = p.join(dir.path, '${newId()}_${p.basename(source)}');
    await File(source).copy(dest);
    return dest;
  }

  Future<String> backup(Project project) async {
    final data = jsonDecode(jsonEncode(project.toJson())) as Json;
    final archive = Archive();
    final paths = <String, String>{};
    final files = {
      ...project.images.map((e) => e.path),
      ...project.layers.map((e) => e.path).where((s) => s.isNotEmpty),
      ...project.layers.map((e) => e.code.logoPath).where((s) => s.isNotEmpty),
    };
    for (final diff in project.overrides.values) {
      for (final layer in diff.values) {
        if (layer['code'] is Map &&
            (layer['code']['logoPath'] as String? ?? '').isNotEmpty) {
          files.add(layer['code']['logoPath']);
        }
        if (layer['path'] is String && (layer['path'] as String).isNotEmpty) {
          files.add(layer['path']);
        }
      }
    }
    final linkedColumns =
        project.layers.map((l) => l.column).where((c) => c.isNotEmpty).toSet();
    for (final diff in project.overrides.values) {
      for (final layer in diff.values) {
        if (layer['column'] is String &&
            (layer['column'] as String).isNotEmpty) {
          linkedColumns.add(layer['column']);
        }
      }
    }
    for (final row in project.rows) {
      for (final column in linkedColumns) {
        final value = row.cells[column];
        if (value != null && value.isNotEmpty) {
          files.add(value);
        }
      }
    }
    for (final file in files) {
      if (await File(file).exists()) {
        final key = 'assets/${paths.length}_${p.basename(file)}';
        paths[file] = key;
        final bytes = await File(file).readAsBytes();
        archive.addFile(ArchiveFile(key, bytes.length, bytes));
      }
    }
    void replace(dynamic v) {
      if (v is Map) {
        for (final key in v.keys.toList()) {
          if (v[key] is String && paths.containsKey(v[key])) {
            v[key] = paths[v[key]];
          } else {
            replace(v[key]);
          }
        }
      } else if (v is List) {
        for (final item in v) {
          replace(item);
        }
      }
    }

    replace(data);
    final fontAssets = <String, String>{};
    final usedFonts = {...project.layers.map((l) => l.font)};
    for (final diff in project.overrides.values) {
      for (final layer in diff.values) {
        if (layer['font'] is String) {
          usedFonts.add(layer['font']);
        }
      }
    }
    for (final name in usedFonts) {
      final file = FontCatalog.imported[name];
      if (file != null && await File(file).exists()) {
        final key = 'fonts/${p.basename(file)}';
        final bytes = await File(file).readAsBytes();
        archive.addFile(ArchiveFile(key, bytes.length, bytes));
        fontAssets[name] = key;
      }
    }
    data['fontAssets'] = fontAssets;
    final bytes = utf8.encode(jsonEncode(data));
    archive.addFile(ArchiveFile('project.json', bytes.length, bytes));
    final output = File(p.join(root.path, '${project.id}_backup.zip'));
    await output.writeAsBytes(ZipEncoder().encode(archive)!);
    return output.path;
  }

  Future<Project> restore(String path) async {
    final archive = ZipDecoder().decodeBytes(await File(path).readAsBytes());
    final manifest = archive.findFile('project.json');
    if (manifest == null) {
      throw const FormatException(
        'This ZIP does not contain a Bulk Image backup.',
      );
    }
    final json = jsonDecode(utf8.decode(manifest.content)) as Json;
    final paths = <String, String>{};
    final dir = await Directory(
      p.join(root.path, 'assets', newId()),
    ).create(recursive: true);
    for (final file in archive.files.where(
      (f) => f.isFile && f.name.startsWith('assets/'),
    )) {
      final destination = p.join(dir.path, p.basename(file.name));
      await File(destination).writeAsBytes(file.content);
      paths[file.name] = destination;
    }
    void replace(dynamic v) {
      if (v is Map) {
        for (final key in v.keys.toList()) {
          if (v[key] is String && paths.containsKey(v[key])) {
            v[key] = paths[v[key]];
          } else {
            replace(v[key]);
          }
        }
      } else if (v is List) {
        for (final item in v) {
          replace(item);
        }
      }
    }

    replace(json);
    final fontAssets = Map<String, dynamic>.from(json['fontAssets'] ?? {});
    if (fontAssets.isNotEmpty) {
      final fontDir = await Directory(
        p.join(root.path, 'fonts'),
      ).create(recursive: true);
      for (final entry in fontAssets.entries) {
        final archived = archive.findFile(entry.value);
        if (archived != null) {
          final output = File(
            p.join(
              fontDir.path,
              '${p.basename(entry.key)}${p.extension(entry.value)}',
            ),
          );
          await output.writeAsBytes(archived.content);
          try {
            await FontCatalog.register(output.path);
          } catch (_) {
            await output.delete();
          }
        }
      }
    }
    final project =
        Project.fromJson(json)
          ..id = newId()
          ..trashed = null
          ..edited = DateTime.now();
    project.name = uniqueProjectName(
      project.name,
      (await all()).map((p) => p.name),
    );
    await save(project);
    return project;
  }
}
