enum VehicleType { passengerCar, motorcycle, busMinibus, truck }

class VehicleProfile {
  final VehicleType type;
  final String name;
  final bool faceVisibleExpected;
  final List<String> supportedSignals;
  final List<String> limitations;
  final double eyeClosureAlertSeconds;
  const VehicleProfile({required this.type, required this.name,
    required this.faceVisibleExpected, required this.supportedSignals,
    required this.limitations, required this.eyeClosureAlertSeconds});
}

const vehicleProfiles = <VehicleProfile>[
  VehicleProfile(type: VehicleType.passengerCar, name: 'Passenger car',
    faceVisibleExpected: true,
    supportedSignals: ['camera_face', 'wearable_context', 'motion'],
    limitations: ['lighting', 'glasses', 'occlusion'],
    eyeClosureAlertSeconds: 2.0),
  VehicleProfile(type: VehicleType.motorcycle, name: 'Motorcycle',
    faceVisibleExpected: false,
    supportedSignals: ['motion', 'wearable_context'],
    limitations: ['helmet hides face', 'vibration'],
    eyeClosureAlertSeconds: 2.0),
  VehicleProfile(type: VehicleType.busMinibus, name: 'Bus / minibus',
    faceVisibleExpected: true,
    supportedSignals: ['camera_face', 'motion'],
    limitations: ['camera angle', 'passenger occlusion'],
    eyeClosureAlertSeconds: 2.0),
  VehicleProfile(type: VehicleType.truck, name: 'Truck',
    faceVisibleExpected: true,
    supportedSignals: ['camera_face', 'motion'],
    limitations: ['cab height', 'night driving'],
    eyeClosureAlertSeconds: 2.0),
];
