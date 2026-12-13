import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('clublink.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    String path;
    if (kIsWeb) {
      path = filePath; // Web uses a virtual file system
    } else {
      final dbPath = await getDatabasesPath();
      path = join(dbPath, filePath);
    }

    return await openDatabase(
      path,
      version: 7,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password TEXT NOT NULL,
        profile_picture TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE clubs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        is_private INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE memberships (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        club_id INTEGER NOT NULL,
        role TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id),
        FOREIGN KEY (club_id) REFERENCES clubs (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE membership_requests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        club_id INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        FOREIGN KEY (user_id) REFERENCES users (id),
        FOREIGN KEY (club_id) REFERENCES clubs (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE announcements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        club_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        event_date TEXT,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (club_id) REFERENCES clubs (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        club_id INTEGER NOT NULL,
        user_id INTEGER NOT NULL,
        message TEXT NOT NULL,
        timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (club_id) REFERENCES clubs (id),
        FOREIGN KEY (user_id) REFERENCES users (id)
      )
    ''');

    // Optional: Insert some initial dummy data for testing
    await db.insert('clubs', {
      'name': 'Photography Club',
      'category': 'Art',
      'is_private': 0,
    });
    await db.insert('clubs', {
      'name': 'Coding Society',
      'category': 'Tech',
      'is_private': 1,
    });
    await db.insert('clubs', {
      'name': 'Chess Club',
      'category': 'Sports',
      'is_private': 0,
    });
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    debugPrint(
      '--- DATABASE UPGRADE: oldVersion=$oldVersion, newVersion=$newVersion ---',
    );
    if (oldVersion < 2) {
      // 1. Recreate 'clubs' table to remove the old 'role' column
      await db.execute('ALTER TABLE clubs RENAME TO clubs_old');
      await db.execute('''
        CREATE TABLE clubs (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          category TEXT NOT NULL,
          is_private INTEGER NOT NULL DEFAULT 0
        )
      ''');

      // 2. Copy data from old table to new table (ignoring the 'role' column)
      await db.execute('''
        INSERT INTO clubs (id, name, category, is_private)
        SELECT id, name, category, is_private FROM clubs_old
      ''');

      // 3. Delete the old temporary table
      await db.execute('DROP TABLE clubs_old');

      // Add the new tables if they don't exist
      await db.execute('''
        CREATE TABLE IF NOT EXISTS memberships (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id INTEGER NOT NULL,
          club_id INTEGER NOT NULL,
          role TEXT NOT NULL,
          FOREIGN KEY (user_id) REFERENCES users (id),
          FOREIGN KEY (club_id) REFERENCES clubs (id)
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS membership_requests (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id INTEGER NOT NULL,
          club_id INTEGER NOT NULL,
          status TEXT NOT NULL DEFAULT 'pending',
          FOREIGN KEY (user_id) REFERENCES users (id),
          FOREIGN KEY (club_id) REFERENCES clubs (id)
        )
      ''');
    }

    if (oldVersion < 3) {
      // Force recreation of the clubs table to resolve 'NOT NULL constraint failed' errors
      // caused by lingering 'role' or 'rolw' columns from version 1.

      // 1. Clean up any previous failed migration attempts
      await db.execute('DROP TABLE IF EXISTS clubs_old');

      // 2. Rename current table
      await db.execute('ALTER TABLE clubs RENAME TO clubs_old');

      // 3. Create fresh table with correct schema
      await db.execute('''
        CREATE TABLE clubs (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          category TEXT NOT NULL,
          is_private INTEGER NOT NULL DEFAULT 0
        )
      ''');

      // 4. Migrate data (ignore columns like 'role' or 'rolw' that don't exist in the new schema)
      await db.execute('''
        INSERT INTO clubs (id, name, category, is_private)
        SELECT id, name, category, is_private FROM clubs_old
      ''');

      // 5. Cleanup
      await db.execute('DROP TABLE clubs_old');
    }

    if (oldVersion < 4) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS announcements (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          club_id INTEGER NOT NULL,
          title TEXT NOT NULL,
          content TEXT NOT NULL,
          created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          FOREIGN KEY (club_id) REFERENCES clubs (id)
        )
      ''');
    }

    if (oldVersion < 5) {
      await db.execute('ALTER TABLE announcements ADD COLUMN event_date TEXT');
    }

    if (oldVersion < 6) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS messages (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          club_id INTEGER NOT NULL,
          user_id INTEGER NOT NULL,
          message TEXT NOT NULL,
          timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          FOREIGN KEY (club_id) REFERENCES clubs (id),
          FOREIGN KEY (user_id) REFERENCES users (id)
        )
      ''');
    }

    if (oldVersion < 7) {
      await db.execute('ALTER TABLE users ADD COLUMN profile_picture TEXT');
    }
  }

  String _hashPassword(String password) {
    final bytes = utf8.encode(password);
    return sha256.convert(bytes).toString();
  }

  Future<int> registerUser(String name, String email, String password) async {
    final db = await instance.database;

    // Check if user already exists
    final List<Map<String, dynamic>> existingUser = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email],
    );

    if (existingUser.isNotEmpty) {
      throw Exception('Email already exists');
    }

    final hashedPassword = _hashPassword(password);
    final data = {'name': name, 'email': email, 'password': hashedPassword};
    return await db.insert(
      'users',
      data,
      conflictAlgorithm: ConflictAlgorithm.fail,
    );
  }

  Future<Map<String, dynamic>?> loginUser(String email, String password) async {
    final db = await instance.database;
    final hashedPassword = _hashPassword(password);
    final result = await db.query(
      'users',
      where: 'email = ? AND password = ?',
      whereArgs: [email, hashedPassword],
    );
    if (result.isNotEmpty) {
      return result.first;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> getClubs({
    String? query,
    int? userId,
    bool myClubsOnly = true,
  }) async {
    final db = await instance.database;

    if (myClubsOnly) {
      if (userId == null) return [];

      // Return clubs user is a member of (for Home page)
      return await db.rawQuery(
        '''
        SELECT c.*, m.role
        FROM clubs c
        JOIN memberships m ON c.id = m.club_id
        WHERE m.user_id = ? ${query != null && query.isNotEmpty ? 'AND c.name LIKE ?' : ''}
      ''',
        [userId, if (query != null && query.isNotEmpty) '%$query%'],
      );
    }

    // Return all clubs (for Browse page), including user role if userId provided
    return await db.rawQuery(
      '''
      SELECT c.*, m.role 
      FROM clubs c
      LEFT JOIN memberships m ON c.id = m.club_id ${userId != null ? 'AND m.user_id = ?' : ''}
      ${query != null && query.isNotEmpty ? 'WHERE c.name LIKE ?' : ''}
    ''',
      [
        if (userId != null) userId,
        if (query != null && query.isNotEmpty) '%$query%',
      ],
    );
  }

  Future<int> joinClub(
    int userId,
    String name,
    String role,
    String category,
    int isPrivate,
  ) async {
    final db = await instance.database;

    return await db.transaction((txn) async {
      // 1. Create the club
      final clubId = await txn.insert('clubs', {
        'name': name,
        'category': category,
        'is_private': isPrivate,
      });

      // 2. Create the membership for the creator (Owner/President)
      await txn.insert('memberships', {
        'user_id': userId,
        'club_id': clubId,
        'role': role,
      });

      return clubId;
    });
  }

  Future<int> updateClub(
    int id,
    String name,
    String category,
    int isPrivate,
  ) async {
    final db = await instance.database;
    final data = {'name': name, 'category': category, 'is_private': isPrivate};
    return await db.update('clubs', data, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> leaveClub(int userId, int clubId) async {
    final db = await instance.database;
    return await db.delete(
      'memberships',
      where: 'user_id = ? AND club_id = ?',
      whereArgs: [userId, clubId],
    );
  }

  Future<int> deleteClub(int id) async {
    final db = await instance.database;
    return await db.transaction((txn) async {
      // Remove dependencies first
      await txn.delete('memberships', where: 'club_id = ?', whereArgs: [id]);
      await txn.delete(
        'membership_requests',
        where: 'club_id = ?',
        whereArgs: [id],
      );
      // Finally delete the club
      return await txn.delete('clubs', where: 'id = ?', whereArgs: [id]);
    });
  }

  // --- Membership Request Methods ---

  Future<String?> getMembershipRequestStatus(int userId, int clubId) async {
    final db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.query(
      'membership_requests',
      columns: ['status'],
      where: 'user_id = ? AND club_id = ?',
      whereArgs: [userId, clubId],
    );
    if (maps.isNotEmpty) {
      return maps.first['status'] as String;
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> getClubMembers(int clubId) async {
    final db = await instance.database;
    return await db.rawQuery(
      '''
      SELECT u.id as user_id, u.name as user_name, m.role, u.profile_picture
      FROM memberships m
      JOIN users u ON m.user_id = u.id
      WHERE m.club_id = ?
      ''',
      [clubId],
    );
  }

  Future<int> cancelMembershipRequest(int userId, int clubId) async {
    final db = await instance.database;
    return await db.delete(
      'membership_requests',
      where: 'user_id = ? AND club_id = ? AND status = ?',
      whereArgs: [userId, clubId, 'pending'],
    );
  }

  Future<int> getPendingRequestsCount(int clubId) async {
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM membership_requests WHERE club_id = ? AND status = ?',
      [clubId, 'pending'],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<int> submitMembershipRequest(int userId, int clubId) async {
    final db = await instance.database;
    return await db.insert('membership_requests', {
      'user_id': userId,
      'club_id': clubId,
      'status': 'pending',
    });
  }

  Future<List<Map<String, dynamic>>> getMembershipRequests(int clubId) async {
    final db = await instance.database;
    return await db.rawQuery(
      '''
      SELECT mr.*, u.name as user_name 
      FROM membership_requests mr
      JOIN users u ON mr.user_id = u.id
      WHERE mr.club_id = ? AND mr.status = 'pending'
    ''',
      [clubId],
    );
  }

  Future<int> updateRequestStatus(int requestId, String status) async {
    final db = await instance.database;

    return await db.transaction((txn) async {
      // 1. Update the request status
      final count = await txn.update(
        'membership_requests',
        {'status': status},
        where: 'id = ?',
        whereArgs: [requestId],
      );

      // 2. If approved, automatically create a membership record
      if (status == 'approved') {
        final List<Map<String, dynamic>> requests = await txn.query(
          'membership_requests',
          columns: ['user_id', 'club_id'],
          where: 'id = ?',
          whereArgs: [requestId],
        );

        if (requests.isNotEmpty) {
          final req = requests.first;
          await txn.insert('memberships', {
            'user_id': req['user_id'],
            'club_id': req['club_id'],
            'role': 'Member',
          });
        }
      }
      return count;
    });
  }

  Future<void> transferPresidency(
    int clubId,
    int oldPresidentId,
    int newPresidentId,
  ) async {
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.update(
        'memberships',
        {'role': 'Member'},
        where: 'club_id = ? AND user_id = ?',
        whereArgs: [clubId, oldPresidentId],
      );
      await txn.update(
        'memberships',
        {'role': 'President'},
        where: 'club_id = ? AND user_id = ?',
        whereArgs: [clubId, newPresidentId],
      );
    });
  }

  Future<int> createAnnouncement(
    int clubId,
    String title,
    String content,
    String? eventDate,
  ) async {
    final db = await instance.database;
    return await db.insert('announcements', {
      'club_id': clubId,
      'title': title,
      'content': content,
      'event_date': eventDate,
    });
  }

  Future<List<Map<String, dynamic>>> getAnnouncements(int clubId) async {
    final db = await instance.database;
    return await db.query(
      'announcements',
      where: 'club_id = ?',
      whereArgs: [clubId],
      orderBy: 'created_at DESC',
    );
  }

  Future<int> sendMessage(int clubId, int userId, String message) async {
    final db = await instance.database;
    return await db.insert('messages', {
      'club_id': clubId,
      'user_id': userId,
      'message': message,
    });
  }

  Future<List<Map<String, dynamic>>> getMessages(int clubId) async {
    final db = await instance.database;
    return await db.rawQuery(
      '''
      SELECT m.*, u.name as user_name 
      FROM messages m
      JOIN users u ON m.user_id = u.id
      WHERE m.club_id = ?
      ORDER BY m.timestamp DESC
      ''',
      [clubId],
    );
  }

  Future<int> updateUserName(int userId, String newName) async {
    final db = await instance.database;
    return await db.update(
      'users',
      {'name': newName},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<int> updateUserProfilePicture(int userId, String? imagePath) async {
    final db = await instance.database;
    return await db.update(
      'users',
      {'profile_picture': imagePath},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  /// Helper method to inspect the database in the Console
  Future<void> debugPrintAllUsers() async {
    final db = await instance.database;
    final List<Map<String, dynamic>> users = await db.query('users');
    debugPrint('--- DATABASE USERS ---');
    for (var user in users) {
      debugPrint(user.toString());
    }
  }
}
