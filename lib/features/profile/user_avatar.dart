import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/preferences/preferences_cubit.dart';
import '../../bloc/session/session_bloc.dart';
import '../../core/theme.dart';

/// The user's picture, or their first initial when they have not set one.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    this.radius = 30,
    this.background,
    this.foreground,
  });

  final double radius;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final path = context.select(
      (PreferencesCubit c) => c.state.profile.photoPath,
    );
    final name = context.select((SessionBloc b) => b.state.name);
    final file = path == null ? null : File(path);
    final hasPhoto = file != null && file.existsSync();

    return CircleAvatar(
      radius: radius,
      backgroundColor: background ?? Colors.white,
      backgroundImage: hasPhoto ? FileImage(file) : null,
      child: hasPhoto
          ? null
          : Text(
              name.isEmpty ? '?' : name.characters.first.toUpperCase(),
              style: TextStyle(
                fontSize: radius * 0.85,
                fontWeight: FontWeight.w800,
                color: foreground ?? AppColors.primary,
              ),
            ),
    );
  }
}
