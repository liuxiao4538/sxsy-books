// 设置项持久化：字体大小 / 加载与分页 / 图片加载 / 帖子动图 / 论坛偏好。
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsPrefsService {
  SettingsPrefsService._();
  static final instance = SettingsPrefsService._();

  static const _kFontScale = 'sxsy_font_scale_v1';
  static const _kAutoLoadNext = 'sxsy_auto_load_next_v1';
  static const _kImageLoadMode = 'sxsy_image_load_mode_v1';
  static const _kGifMode = 'sxsy_gif_mode_v1';
  static const _kHideCredit = 'sxsy_hide_credit_v1';

  /// 全局文字缩放，MaterialApp 通过 ValueListenableBuilder 实时生效。
  final ValueNotifier<double> fontScale = ValueNotifier<double>(1.0);
  bool autoLoadNext = false;
  String imageLoadMode = 'auto'; // auto=自动加载 / manual=点击查看
  String gifMode = 'inline'; // inline=直接播放 / viewer=仅在查看器播放
  bool hideCredit = false; // 论坛偏好：我的页隐藏积分卡

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    fontScale.value = prefs.getDouble(_kFontScale) ?? 1.0;
    autoLoadNext = prefs.getBool(_kAutoLoadNext) ?? false;
    imageLoadMode = prefs.getString(_kImageLoadMode) ?? 'auto';
    gifMode = prefs.getString(_kGifMode) ?? 'inline';
    hideCredit = prefs.getBool(_kHideCredit) ?? false;
  }

  Future<void> setFontScale(double v) async {
    fontScale.value = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kFontScale, v);
  }

  Future<void> setAutoLoadNext(bool v) async {
    autoLoadNext = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kAutoLoadNext, v);
  }

  Future<void> setImageLoadMode(String v) async {
    imageLoadMode = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kImageLoadMode, v);
  }

  Future<void> setGifMode(String v) async {
    gifMode = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kGifMode, v);
  }

  Future<void> setHideCredit(bool v) async {
    hideCredit = v;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kHideCredit, v);
  }
}
