// 保留 Flutter 3.41 的 Material 类型与主题兼容性；新版 SDK 弃用了此入口，
// 但旧版尚无 material_ui。仅在这里兼容入口弃用，其他弃用诊断照常检查。
// 最低支持版本可以统一使用新入口后，再移除此兼容层。
// ignore: deprecated_member_use
export 'package:flutter/material.dart';
