# personal_budget_tracking_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Run on Android over USB on Windows

Start the Django development server on port 8000, connect one Android phone over
USB, and accept the USB debugging prompt. The server restores port forwarding
when the phone reconnects. If the app is already installed, open it directly on
the phone.

To install an updated build, run this from the Flutter directory in PowerShell:

```powershell
.\run-android.cmd
```

The script forwards port 8000 over USB and starts the app independently of the
Flutter terminal. Use `.\run-android.cmd --attach` for hot reload and debugger
output. If more than one Android device is connected, pass its device ID after
the optional `--attach` flag.
Run the script again for a new session after reconnecting the phone.
