SILONG — notification icon
==========================

WHERE THIS GOES
  Extract the "assets" folder into your Godot PROJECT ROOT (the folder
  that holds project.godot). It merges with your existing assets folder;
  nothing is overwritten.

  Final path should read:
    <your project>/assets/NotificationSchedulerPlugin/android/drawable-mdpi/ic_silong_notification.png
    ...and the same file in drawable-hdpi, -xhdpi, -xxhdpi, -xxxhdpi.

THEN IN GODOT
  1. Let Godot import the new files.
  2. Open game.tscn and select the TreeReminder node.
  3. Inspector > Small Icon Name:   ic_silong_notification
     (no .png, no folder — just the name)
  4. Export the APK again.

WANT THE OUTLINE LOOK INSTEAD?
  The folder "alternative_outline_version" holds the same icon drawn as
  an outline. To use it, copy its drawable-* folders over the ones above,
  then delete the alternative_outline_version folder. Keep only one set:
  extra folders in here are harmless but confusing later.

WHY THE ICON IS PLAIN WHITE
  Android ignores the colours of a notification icon and tints the shape
  itself, so it must be a white silhouette on a transparent background.
  A coloured logo would appear as a white blob.
