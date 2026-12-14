import 'package:cloud_functions/cloud_functions.dart';

import '../../auth/domain/session.dart';
import '../domain/admin_models.dart';

class AdminRepository {
  AdminRepository(this._functions, this._auth);
  final FirebaseFunctions _functions;
  final AuthRepository _auth;

  Future<DataMap> _invoke(String method, DataMap input) async {
    final callable = _functions.httpsCallable(
      method,
      options: HttpsCallableOptions(timeout: const Duration(seconds: 185)),
    );
    final result = await callable.call(input);
    return DataMap.from(result.data as Map);
  }

  Future<AdminOverview> overview() async =>
      AdminOverview.fromMap(await _invoke('adminOverview', {}));

  Future<DirectoryPage> search(Search search) async {
    final data = await _invoke('manageUsers', {
      'action': 'list',
      'query': search.query,
      'cursor': search.cursor,
    });
    return DirectoryPage([
      for (final row in data['members'] as List)
        Member.fromMap(DataMap.from(row as Map)),
    ], data['cursor'] as String?);
  }

  Future<Member> create(String name, String email) async => Member.fromMap(
    await _invoke('manageUsers', {
      'action': 'create',
      'name': name.trim(),
      'email': email.trim(),
    }),
  );

  Future<void> change(Member user, AccountAction action) async {
    if (action == AccountAction.reset) {
      await _auth.resetPassword(user.email);
      return;
    }
    final operation = switch (action) {
      AccountAction.promote || AccountAction.demote => 'role',
      AccountAction.remove => 'delete',
      _ => action.name,
    };
    await _invoke('manageUsers', {
      'uid': user.uid,
      'action': operation,
      if (operation == 'role')
        'role': action == AccountAction.promote ? 'admin' : 'student',
    });
  }

  Future<Delivery> broadcast(String title, String body) async {
    final result = await _invoke('broadcast', {
      'title': title.trim(),
      'body': body.trim(),
    });
    return (
      accepted: result['accepted'] as int,
      failed: result['failed'] as int,
    );
  }
}
