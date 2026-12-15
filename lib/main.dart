import 'package:flutter/material.dart';

import 'app.dart';
import 'services/forum_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = ForumRepository();
  runApp(SxsyApp(repo: repo));
}
