import SwiftUI
import MapKit

struct TripStat<Value: View>: View {
    let label: String
    let value: Value

    init(_ label: String, _ value: Value) {
        self.label = label
        self.value = value
    }

    var body: some View {
        VStack(spacing: Size.extraSmall) {
            value
                .font(.manropeBold(Font.heading))
                .monospacedDigit()
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.manropeRegular(Font.label))
                .foregroundStyle(Color.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }
    
    func formatDistance(_ meters: CLLocationDistance) -> String {
        Units.current.distance(meters)
    }
}

func pathMeters(_ path: [CLLocationCoordinate2D]) -> CLLocationDistance {
    zip(path, path.dropFirst()).reduce(0) {
        $0 + MKMapPoint($1.0).distance(to: MKMapPoint($1.1))
    }
}

func formatDistance(_ meters: CLLocationDistance) -> String {
    Measurement(value: meters, unit: UnitLength.meters)
        .formatted(.measurement(width: .abbreviated, usage: .road))
}
