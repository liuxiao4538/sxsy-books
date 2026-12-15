// 设置页"首页版块"入口：全屏复用 ForumDisplayCard，功能与「我的」tab 内一致。
import 'package:flutter/material.dart';

import '../../services/forum_repository.dart';
import 'forum_display_card.dart';

class ForumDisplayScreen extends StatelessWidget {
  const ForumDisplayScreen({super.key, required this.repo});
  final ForumRepository repo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('首页版块'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [ForumDisplayCard(repo: repo)],
      ),
    );
  }
}
