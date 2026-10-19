/// Represents a friend user in the social module.
class FriendUser {
  const FriendUser({
    required this.id,
    required this.username,
    required this.firstName,
  });

  final String id;
  final String username;
  final String firstName;
}

/// Represents a single run activity shared by a friend.
class FriendActivity {
  FriendActivity({
    required this.id,
    required this.friend,
    required this.distanceKm,
    required this.timeSeconds,
    required this.date,
    this.kudosCount = 0,
    this.hasGivenKudos = false,
  });

  final String id;
  final FriendUser friend;
  final double distanceKm;
  final int timeSeconds;
  final DateTime date;
  int kudosCount;
  bool hasGivenKudos;

  double get paceMinPerKm =>
      timeSeconds > 0 && distanceKm > 0 ? (timeSeconds / 60.0) / distanceKm : 0;
}
