import 'dart:async';
import '../../../domain/models/post.dart';
import 'buddy_api.dart';

/// Work that runs at set times.
mixin RoutinesApi on BuddyApi {
  /// Create a delayed or periodic routine in a room.
  Future<Map<String, dynamic>> createRoutine(
    String spaceId, {
    String roomId = '',
    String name = '',
    required String type, // delayed | periodic
    String target = '',
    required String task,
    int delaySec = 0,
    int intervalSec = 0,
  }) async {
    final resp = await client.call('routines', 'create', body: {
      'space': spaceId,
      if (roomId.isNotEmpty) 'room': roomId,
      if (name.isNotEmpty) 'name': name,
      'type': type,
      if (target.isNotEmpty) 'target': target,
      'task': task,
      if (delaySec > 0) 'delay_sec': delaySec,
      if (intervalSec > 0) 'interval_sec': intervalSec,
    });
    return (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
  }

  /// List the routines of a room.
  Future<List<Map<String, dynamic>>> fetchRoutines(String spaceId,
      {String roomId = ''}) async {
    final resp = await client.call('routines', 'list', body: {
      'space': spaceId,
      if (roomId.isNotEmpty) 'room': roomId,
    });
    final list = (resp.body as Map?)?['routines'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().toList();
  }

  /// Update a routine's task/timing.
  Future<Map<String, dynamic>> updateRoutine(
    String routineId, {
    String name = '',
    String target = '',
    String task = '',
    int delaySec = 0,
    int intervalSec = 0,
  }) async {
    final resp = await client.call('routines', 'update', body: {
      'routine': routineId,
      if (name.isNotEmpty) 'name': name,
      if (target.isNotEmpty) 'target': target,
      if (task.isNotEmpty) 'task': task,
      if (delaySec > 0) 'delay_sec': delaySec,
      if (intervalSec > 0) 'interval_sec': intervalSec,
    });
    return (resp.body as Map?)?.cast<String, dynamic>() ?? const {};
  }

  /// Delete a routine.
  Future<void> deleteRoutine(String routineId) async {
    await client.call('routines', 'delete', body: {'routine': routineId});
  }

  /// Pause / resume a routine.
  Future<void> setRoutineStatus(String routineId, bool paused) async {
    await client.call('routines', paused ? 'pause' : 'resume',
        body: {'routine': routineId});
  }

  /// Search posts (`posts.post_search`: query, limit, offset). For a following
  /// feed Expo uses `posts.post_feed` with `following: true`, not a scope.
  Future<List<SocialPost>> searchPosts(String query,
      {bool following = false, int limit = 20, int offset = 0}) async {
    if (following && query.trim().isEmpty) {
      final resp = await client.call('posts', 'post_feed', body: {
        'following': true,
        'limit': limit,
        if (offset > 0) 'offset': offset,
      });
      final list = (resp.body as Map?)?['posts'] as List? ?? [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(SocialPost.fromJson)
          .toList();
    }
    final resp = await client.call('posts', 'post_search', body: {
      'query': query,
      'limit': limit,
      if (offset > 0) 'offset': offset,
    });
    final list = (resp.body as Map?)?['posts'] as List? ?? [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(SocialPost.fromJson)
        .toList();
  }

  /// Top post authors by engagement.
  Future<List<Map<String, dynamic>>> fetchLeaderboard({int limit = 10}) async {
    final resp =
        await client.call('posts', 'leaderboard', body: {'limit': limit});
    final list = (resp.body as Map?)?['leaderboard'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().toList();
  }
}
