import '../../auth/domain/session.dart';

typedef DataMap = Map<String, dynamic>;

class AdminOverview {
  const AdminOverview(this.total, this.admins, this.disabled, this.counts);

  final int total;
  final int admins;
  final int disabled;
  final Map<String, int> counts;
  int get documents => counts.values.fold(0, (a, b) => a + b);

  factory AdminOverview.fromMap(DataMap json) => AdminOverview(
    json['total'] as int,
    json['admins'] as int,
    json['disabled'] as int,
    Map<String, int>.from(json['counts'] as Map),
  );
}

class Member {
  const Member({
    required this.uid,
    required this.email,
    required this.name,
    required this.role,
    required this.verified,
    required this.disabled,
  });

  final String uid, email, name;
  final Role role;
  final bool verified, disabled;
  String get label => name.isEmpty ? (email.isEmpty ? uid : email) : name;

  factory Member.fromMap(DataMap json) => Member(
    uid: json['uid'] as String,
    email: json['email'] as String,
    name: json['name'] as String,
    role: Role.values.byName(json['role'] as String),
    verified: json['verified'] as bool,
    disabled: json['disabled'] as bool,
  );
}

class DirectoryPage {
  const DirectoryPage(this.members, this.next);
  final List<Member> members;
  final String? next;
}

enum AccountAction { promote, demote, disable, enable, remove, reset }

typedef Delivery = ({int accepted, int failed});
typedef Search = ({String query, String? cursor});
