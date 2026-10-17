import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/utils/atomic_file_storage.dart';
import '../models/certificate_project.dart';

class ProjectRepository {
  ProjectRepository({AtomicFileStorage storage = const AtomicFileStorage()})
    : _storage = storage;

  final AtomicFileStorage _storage;

  Future<Directory> get rootDir async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, AppConstants.projectsFolder));
    await dir.create(recursive: true);
    return dir;
  }

  Future<Directory> projectDir(String projectId) async {
    final root = await rootDir;
    final dir = Directory(p.join(root.path, 'projects', projectId));
    await dir.create(recursive: true);
    await Directory(p.join(dir.path, 'assets')).create(recursive: true);
    await Directory(p.join(dir.path, 'fonts')).create(recursive: true);
    await Directory(p.join(dir.path, 'versions')).create(recursive: true);
    return dir;
  }

  Future<List<CertificateProject>> listProjects() async {
    final root = await rootDir;
    final projects = Directory(p.join(root.path, 'projects'));
    if (!await projects.exists()) {
      return const [];
    }
    final items = <CertificateProject>[];
    await for (final entity in projects.list()) {
      if (entity is! Directory) {
        continue;
      }
      final project = await readProject(entity.path);
      if (project != null) {
        items.add(project);
      }
    }
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  }

  Future<CertificateProject?> readProject(String dirPath) async {
    final projectJson = await _storage.readJsonMap(
      File(p.join(dirPath, 'project.json')),
    );
    final dataJson = await _storage.readJsonMap(
      File(p.join(dirPath, 'data.json')),
    );
    if (projectJson == null || dataJson == null) {
      return null;
    }
    return CertificateProject.fromJson(
      projectJson: projectJson,
      dataJson: dataJson,
    );
  }

  Future<void> saveProject(CertificateProject project) async {
    final dir = await projectDir(project.id);
    await _storage.writeJson(
      File(p.join(dir.path, 'project.json')),
      project.toProjectJson(),
    );
    await _storage.writeJson(
      File(p.join(dir.path, 'data.json')),
      project.toDataJson(),
    );
  }

  Future<CertificateProject> createSampleProject() async {
    final project = CertificateProject.sample();
    await saveProject(project);
    return project;
  }

  Future<File> copyAsset(String projectId, File source) async {
    final dir = await projectDir(projectId);
    final name =
        '${DateTime.now().microsecondsSinceEpoch}_${p.basename(source.path)}';
    final target = File(p.join(dir.path, 'assets', name));
    return source.copy(target.path);
  }

  Future<File> copyFont(String projectId, File source) async {
    final dir = await projectDir(projectId);
    final target = File(p.join(dir.path, 'fonts', p.basename(source.path)));
    return source.copy(target.path);
  }

  Future<File> backupProject(CertificateProject project) async {
    await saveProject(project);
    final dir = await projectDir(project.id);
    final root = await rootDir;
    final out = File(
      p.join(
        root.path,
        '${project.name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_')}_${project.id}.zip',
      ),
    );
    final encoder = ZipFileEncoder();
    encoder.create(out.path);
    encoder.addDirectory(dir, includeDirName: false);
    encoder.close();
    return out;
  }

  Future<void> snapshot(CertificateProject project, String label) async {
    final dir = await projectDir(project.id);
    final versions = Directory(p.join(dir.path, 'versions'));
    await versions.create(recursive: true);
    final stamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    await _storage.writeJson(File(p.join(versions.path, '$stamp.json')), {
      'label': label,
      'project': project.toProjectJson(),
      'data': project.toDataJson(),
    });
    final files =
        versions
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.json'))
            .toList()
          ..sort((a, b) => b.path.compareTo(a.path));
    for (final file in files.skip(AppConstants.maxVersionSnapshots)) {
      await file.delete();
    }
  }
}
