import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';

// Explicit SQL avoids generated sources; all writes still use Drift transactions.
class AppDatabase extends GeneratedDatabase {
  AppDatabase(File file) : super(NativeDatabase.createInBackground(file));
  AppDatabase.memory() : super(NativeDatabase.memory());
  @override
  int get schemaVersion => 1;
  @override
  Iterable<TableInfo<Table, Object?>> get allTables => const [];
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => const [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await customStatement(
        'CREATE TABLE projects (id TEXT PRIMARY KEY, payload TEXT NOT NULL)',
      );
      for (final table in ['images', 'recipients', 'layers', 'overrides']) {
        await customStatement(
          'CREATE TABLE $table (project_id TEXT NOT NULL, id TEXT NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(project_id,id))',
        );
      }
    },
  );
}
