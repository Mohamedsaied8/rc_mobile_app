import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:convert';
import 'dart:typed_data';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Robotics Corner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF030712),
        primaryColor: const Color(0xFF00A99D),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00A99D),
          secondary: Color(0xFF00E5FF),
        ),
        fontFamily: 'Inter',
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _currentIndex = 0;

  // Bluetooth State
  BluetoothDevice? _connectedDevice;
  BluetoothConnection? _connection;
  bool _isConnecting = false;

  // Config State
  int dofCount = 4;
  List<double> jointValues = List.filled(8, 90.0);
  
  Map<String, String> config = {
    'up': 'F',
    'down': 'B',
    'left': 'L',
    'right': 'R',
    'stop': 'S',
    'speedInc': 'U',
    'speedDec': 'D'
  };

  void _connectBluetooth() async {
    setState(() => _isConnecting = true);
    
    // Request runtime permissions required for Android 12+ Nearby Devices
    try {
      await [
        Permission.bluetooth,
        Permission.bluetoothConnect,
        Permission.bluetoothScan,
        Permission.location,
      ].request();
    } catch (e) {
      debugPrint("Permission error: $e");
    }

    List<BluetoothDevice> pairedDevices = [];
    try {
      pairedDevices = await FlutterBluetoothSerial.instance.getBondedDevices();
    } catch (e) {
      debugPrint("SPP Error: $e");
    }

    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF111827),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text("Paired HC-05/06 Devices", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF00A99D))),
            ),
            const Text("Please pair your robot in Android Settings first!", style: TextStyle(fontSize: 10, color: Colors.grey)),
            const SizedBox(height: 10),
            Expanded(
              child: pairedDevices.isEmpty 
                  ? const Center(child: Text("No paired devices found.", style: TextStyle(color: Colors.white54)))
                  : ListView.builder(
                      itemCount: pairedDevices.length,
                      itemBuilder: (c, i) {
                        final d = pairedDevices[i];
                        return ListTile(
                          leading: const Icon(Icons.bluetooth, color: Colors.grey),
                          title: Text(d.name ?? "Unknown Device", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                          subtitle: Text(d.address, style: const TextStyle(color: Colors.white54, fontSize: 10)),
                          trailing: ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF00A99D), foregroundColor: Colors.white),
                            child: const Text('CONNECT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                            onPressed: () async {
                              Navigator.pop(context); // close modal
                              setState(() => _isConnecting = true);
                              try {
                                BluetoothConnection connection = await BluetoothConnection.toAddress(d.address);
                                setState(() {
                                  _connectedDevice = d;
                                  _connection = connection;
                                  _isConnecting = false;
                                });
                              } catch (e) {
                                debugPrint("Connection failed: $e");
                                setState(() => _isConnecting = false);
                              }
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    ).whenComplete(() {
      if (_connection == null) {
        setState(() => _isConnecting = false);
      }
    });
  }

  void _disconnectBluetooth() async {
    if (_connection != null) {
      try {
        await _connection!.close();
      } catch (e) {
        debugPrint("Disconnect error: $e");
      }
      setState(() {
        _connectedDevice = null;
        _connection = null;
      });
    }
  }

  void _sendCommand(String cmd) {
    // Print the exact string being sent to the console for debugging
    debugPrint("BLUETOOTH SEND: [ $cmd ]");
    
    if (_connection != null && _connection!.isConnected) {
      _connection!.output.add(Uint8List.fromList(utf8.encode(cmd)));
      _connection!.output.allSent.then((_) {});
    } else {
      // Useful to know if the command was generated but the hardware isn't connected
      debugPrint("BLUETOOTH: Command discarded because hardware is offline.");
    }
  }

  Widget _buildStatusBadge() {
    bool isConnected = _connectedDevice != null;
    return GestureDetector(
      onTap: isConnected ? _disconnectBluetooth : _connectBluetooth,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.transparent,
          border: Border.all(
            color: isConnected ? const Color(0xFF10b981).withAlpha(128) : const Color(0xFFf43f5e).withAlpha(128),
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isConnected ? const Color(0xFF10b981) : Colors.transparent,
                border: isConnected ? null : Border.all(color: const Color(0xFFf43f5e)),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              isConnected ? 'LIVE' : (_isConnecting ? '...' : 'OFFLINE'),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
                color: isConnected ? const Color(0xFF10b981) : Colors.grey[400],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF030712),
        elevation: 0,
        title: Row(
          children: [
            Image.asset('assets/logo.png', height: 32),
            const Spacer(),
            _buildStatusBadge(),
          ],
        ),
      ),
      body: Column(
        children: [
          // Top Navigation Bar
          Container(
            height: 60,
            decoration: const BoxDecoration(
              color: Color(0xFF111827),
              border: Border(bottom: BorderSide(color: Colors.white10)),
            ),
            child: Row(
              children: [
                _buildNavItem(0, Icons.directions_car, 'CAR'),
                _buildNavItem(1, Icons.gamepad, 'ARM'),
                _buildNavItem(2, Icons.settings, 'SETTINGS'),
              ],
            ),
          ),
          
          Expanded(
            child: IndexedStack(
              index: _currentIndex,
              children: [
                _buildCarMode(),
                _buildArmMode(),
                _buildSettingsMode(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label) {
    bool isActive = _currentIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _currentIndex = index),
        child: Container(
          color: isActive ? const Color(0xFF00A99D).withAlpha(15) : Colors.transparent,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 18, color: isActive ? const Color(0xFF00A99D) : Colors.grey[600]),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isActive ? const Color(0xFF00A99D) : Colors.grey[600],
                    ),
                  )
                ],
              ),
              if (isActive)
                Positioned(
                  bottom: 0, left: 0, right: 0,
                  child: Container(
                    height: 2,
                    decoration: const BoxDecoration(
                      color: Color(0xFF00A99D),
                      boxShadow: [BoxShadow(color: Color(0x6600A99D), blurRadius: 10)],
                    ),
                  ),
                )
            ],
          ),
        ),
      ),
    );
  }

  // --- CAR MODE UI ---
  Widget _buildCarMode() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              color: const Color(0xFF111827).withAlpha(200),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white10),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(top: 10, child: _dPadBtn(Icons.keyboard_arrow_up, config['up']!)),
                Positioned(bottom: 10, child: _dPadBtn(Icons.keyboard_arrow_down, config['down']!)),
                Positioned(left: 10, child: _dPadBtn(Icons.keyboard_arrow_left, config['left']!)),
                Positioned(right: 10, child: _dPadBtn(Icons.keyboard_arrow_right, config['right']!)),
                _dPadBtn(Icons.stop_circle, config['stop']!, isStop: true),
              ],
            ),
          ),
          const SizedBox(height: 40),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _speedBtn(Icons.remove, 'Speed', false, config['speedDec']!),
              const SizedBox(width: 16),
              _speedBtn(Icons.add, 'Speed', true, config['speedInc']!),
            ],
          )
        ],
      ),
    );
  }

  Widget _dPadBtn(IconData icon, String cmd, {bool isStop = false}) {
    return Material(
      color: isStop ? Colors.redAccent.withAlpha(20) : const Color(0xFF1F2937),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTapDown: (_) => _sendCommand(cmd),
        onTap: () {}, // Required to trigger the visual ripple effect
        splashColor: isStop ? Colors.red.withAlpha(80) : const Color(0xFF00E5FF).withAlpha(80),
        highlightColor: isStop ? Colors.red.withAlpha(40) : const Color(0xFF00E5FF).withAlpha(40),
        child: SizedBox(
          width: 60, height: 60,
          child: Icon(icon, size: 32, color: isStop ? Colors.redAccent : const Color(0xFF00A99D)),
        ),   
      ),
    );
  }

  Widget _speedBtn(IconData icon, String label, bool isPrimary, String cmd) {
    return Material(
      color: isPrimary ? Colors.transparent : const Color(0xFF111827),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isPrimary ? BorderSide.none : const BorderSide(color: Colors.white10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: isPrimary ? const LinearGradient(
            colors: [Color(0xFF00A99D), Color(0xFF004A55)]
          ) : null,
        ),
        child: InkWell(
          onTapDown: (_) => _sendCommand(cmd),
          onTap: () {}, // Required to trigger the visual ripple effect
          splashColor: Colors.white24,
          highlightColor: Colors.white10,
          child: Container(
            width: 140, height: 56,
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: isPrimary ? Colors.white : Colors.white70),
                const SizedBox(width: 8),
                Text(label, style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isPrimary ? Colors.white : Colors.white70
                )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- ARM MODE UI ---
  Widget _buildArmMode() {
    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: dofCount,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF111827).withAlpha(230),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white10),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Joint ${index + 1}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('${jointValues[index].toInt()}°', style: const TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold)),
                ],
              ),
              Slider(
                value: jointValues[index],
                min: 0,
                max: 180,
                activeColor: const Color(0xFF00A99D),
                onChanged: (val) {
                  setState(() {
                    jointValues[index] = val;
                  });
                  // Send every active slider value separated by a comma
                  String payload = jointValues.sublist(0, dofCount).map((v) => v.toInt()).join(',');
                  _sendCommand("$payload\r\n");
                },
              )
            ],
          ),
        );
      },
    );
  }

  // --- SETTINGS MODE UI ---
  Widget _buildSettingsMode() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF111827).withAlpha(230),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('CONTROL CONFIGURATION', style: TextStyle(
                  color: Color(0xFF00A99D), fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1
                )),
                const SizedBox(height: 20),
                ...config.keys.map((k) => Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(k.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                      Container(
                        width: 100,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF030712),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white10),
                        ),
                        child: TextFormField(
                          initialValue: config[k],
                          maxLength: 3,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Color(0xFF00A99D), fontWeight: FontWeight.bold),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            counterText: '',
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 8),
                          ),
                          onChanged: (val) {
                            config[k] = val;
                          },
                        ),
                      )
                    ],
                  ),
                )),
                const Divider(color: Colors.white10, height: 40),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('DEGREES OF FREEDOM', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                    Text('$dofCount', style: const TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold, fontSize: 16)),
                  ],
                ),
                Slider(
                  value: dofCount.toDouble(),
                  min: 1,
                  max: 8,
                  divisions: 7,
                  activeColor: const Color(0xFF00E5FF),
                  onChanged: (val) {
                    setState(() {
                      dofCount = val.toInt();
                    });
                  },
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}
