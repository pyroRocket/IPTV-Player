import 'package:flutter/material.dart';

import '../device.dart';

/// Text and row size chosen in Display size (1.0 = normal).
final displayScale = ValueNotifier<double>(1.0);

const displaySizes = <(String, double)>[
  ('Small', 0.9),
  ('Normal', 1.0),
  ('Large', 1.2),
  ('Extra large', 1.4),
];

/// A fixed row height that grows with the display size.
double scaled(BuildContext context, double base) => MediaQuery.textScalerOf(context).scale(base);

/// Keeps content away from the screen edges on TVs, which may crop them
/// (overscan). Elsewhere it does nothing.
Widget tvSafe(Widget child) => Device.isTv
    ? Padding(padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 20), child: child)
    : child;
