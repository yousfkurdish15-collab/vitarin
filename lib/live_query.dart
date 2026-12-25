// live_query.dart
// StreamBuilder ـێک کە stream ـەکەی خۆی دروست دەکات. لە ناو TabBarView ـدا بەکاردێت، چونکە
// کاتێک لە نێوان تابەکاندا دەگوازیتەوە ویجێتەکە دادەخرێت و دووبارە دروست دەبێتەوە،
// و بەم شێوەیە هەر جارێک گوێگرتنێکی نوێ دەکرێتەوە بێ کێشە.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class LiveQuery extends StatefulWidget {
  final Stream<QuerySnapshot<Map<String, dynamic>>> Function() create;
  final Widget Function(BuildContext context, AsyncSnapshot<QuerySnapshot<Map<String, dynamic>>> snapshot) builder;

  const LiveQuery({super.key, required this.create, required this.builder});

  @override
  State<LiveQuery> createState() => _LiveQueryState();
}

class _LiveQueryState extends State<LiveQuery> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = widget.create();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: _stream, builder: widget.builder);
  }
}
