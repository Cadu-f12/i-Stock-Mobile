import 'package:flutter/material.dart';

const blue = Color(0xff344895);
const muted = Color(0xff77849b);
const background = Color(0xfff4f5f7);

Widget stockSheetHandle() => Center(
  child: Container(
    width: 48,
    height: 4,
    decoration: BoxDecoration(
      color: const Color(0xffd9dde6),
      borderRadius: BorderRadius.circular(4),
    ),
  ),
);
Widget stockButton(String label, VoidCallback? action) => SizedBox(
  width: double.infinity,
  height: 48,
  child: FilledButton(
    onPressed: action,
    style: FilledButton.styleFrom(
      backgroundColor: blue,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    child: Text(label, textAlign: TextAlign.center),
  ),
);
Widget stockOutline(String label, VoidCallback? action) => SizedBox(
  width: double.infinity,
  height: 48,
  child: OutlinedButton(
    onPressed: action,
    style: OutlinedButton.styleFrom(
      foregroundColor: blue,
      side: const BorderSide(color: Color(0xffd4dbe6)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    child: Text(label),
  ),
);
