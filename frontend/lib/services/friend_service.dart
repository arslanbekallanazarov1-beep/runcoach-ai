import 'package:flutter/foundation.dart';

import '../models/friend_activity.dart';

/// In-memory social service for friends, their runs, and kudos.
/// No backend integration — uses pre-seeded demo data for the MVP.
class FriendService extends ChangeNotifier {
  FriendService() {
    _seedDemoData();
  }

  static const List<FriendUser> communityDirectory = [
    FriendUser(id: 'friend-1', username: 'ali_runner', firstName: 'Ali'),
    FriendUser(id: 'friend-2', username: 'dina_almaty', firstName: 'Dina'),
    FriendUser(id: 'friend-3', username: 'nurzhan_km', firstName: 'Nurzhan'),
    FriendUser(id: 'comm-1', username: 'marat_pace', firstName: 'Marat'),
    FriendUser(id: 'comm-2', username: 'elena_run', firstName: 'Elena'),
    FriendUser(id: 'comm-3', username: 'arman_marathon', firstName: 'Arman'),
    FriendUser(id: 'comm-4', username: 'sofia_trail', firstName: 'Sofia'),
    FriendUser(id: 'comm-5', username: 'serik_fast', firstName: 'Serik'),
  ];

  final List<FriendUser> _friends = [];
  final List<FriendActivity> _feed = [];

  List<FriendUser> get friends => List.unmodifiable(_friends);
  List<FriendActivity> get feed => List.unmodifiable(_feed);

  /// Check if a user with given username is currently a friend.
  bool isFriend(String username) {
    final clean = username.trim().replaceFirst('@', '').toLowerCase();
    return _friends.any((f) => f.username.toLowerCase() == clean);
  }

  /// Search available community users by @username or name.
  List<FriendUser> searchUsers(String query) {
    final clean = query.trim().replaceFirst('@', '').toLowerCase();
    if (clean.isEmpty) {
      return List.unmodifiable(communityDirectory);
    }
    return communityDirectory.where((u) {
      return u.username.toLowerCase().contains(clean) ||
          u.firstName.toLowerCase().contains(clean);
    }).toList();
  }

  /// Follow a friend user. Returns true if newly followed, false if already friends.
  bool followUser(FriendUser user) {
    final clean = user.username.trim().replaceFirst('@', '').toLowerCase();
    if (_friends.any((f) => f.username.toLowerCase() == clean)) {
      return false;
    }
    _friends.add(user);
    // Add sample recent activity if friend doesn't have an item in feed
    if (!_feed.any((a) => a.friend.username.toLowerCase() == clean)) {
      _feed.insert(
        0,
        FriendActivity(
          id: 'activity-user-${user.username}',
          friend: user,
          distanceKm: 6.5,
          timeSeconds: 34 * 60 + 20,
          date: DateTime.now().subtract(const Duration(minutes: 45)),
          kudosCount: 2,
        ),
      );
    }
    notifyListeners();
    return true;
  }

  void _seedDemoData() {
    const aliUser = FriendUser(
      id: 'friend-1',
      username: 'ali_runner',
      firstName: 'Ali',
    );
    const dinaUser = FriendUser(
      id: 'friend-2',
      username: 'dina_almaty',
      firstName: 'Dina',
    );
    const nurzhanUser = FriendUser(
      id: 'friend-3',
      username: 'nurzhan_km',
      firstName: 'Nurzhan',
    );

    _friends.addAll([aliUser, dinaUser, nurzhanUser]);

    final now = DateTime.now();
    _feed.addAll([
      FriendActivity(
        id: 'activity-1',
        friend: aliUser,
        distanceKm: 8.4,
        timeSeconds: 48 * 60 + 12,
        date: now.subtract(const Duration(hours: 2)),
        kudosCount: 3,
      ),
      FriendActivity(
        id: 'activity-2',
        friend: dinaUser,
        distanceKm: 5.0,
        timeSeconds: 31 * 60 + 45,
        date: now.subtract(const Duration(hours: 5)),
        kudosCount: 7,
      ),
      FriendActivity(
        id: 'activity-3',
        friend: nurzhanUser,
        distanceKm: 12.0,
        timeSeconds: 68 * 60 + 30,
        date: now.subtract(const Duration(hours: 18)),
        kudosCount: 12,
      ),
      FriendActivity(
        id: 'activity-4',
        friend: aliUser,
        distanceKm: 3.2,
        timeSeconds: 19 * 60 + 5,
        date: now.subtract(const Duration(days: 1, hours: 3)),
        kudosCount: 1,
      ),
    ]);
  }

  /// Toggle kudos for a given activity.
  void toggleKudos(String activityId) {
    final index = _feed.indexWhere((a) => a.id == activityId);
    if (index < 0) return;
    final activity = _feed[index];
    if (activity.hasGivenKudos) {
      activity.kudosCount--;
      activity.hasGivenKudos = false;
    } else {
      activity.kudosCount++;
      activity.hasGivenKudos = true;
    }
    notifyListeners();
  }

  /// Add a friend by username. Matches community user if found, or creates a new one.
  /// Returns true if added, false if already present.
  bool addFriendByUsername(String username) {
    final normalized = username.trim().replaceFirst('@', '').toLowerCase();
    if (normalized.isEmpty) return false;
    if (_friends.any((f) => f.username.toLowerCase() == normalized)) {
      return false;
    }
    final matchedCommunity = communityDirectory
        .where((u) => u.username.toLowerCase() == normalized)
        .firstOrNull;
    final friendToAdd = matchedCommunity ??
        FriendUser(
          id: 'friend-${DateTime.now().millisecondsSinceEpoch}',
          username: normalized,
          firstName: username.trim().replaceFirst('@', ''),
        );
    return followUser(friendToAdd);
  }
}
