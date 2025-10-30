//
//  PlanetaryHourSwift2025App.swift
//  PlanetaryHourSwift2025
//
//  Created by Xcode Developer on 10/29/25.
//

import SwiftUI
import WeatherKit
import CoreLocation
import Observation
import Combine

@MainActor
@Observable
class SunHoursViewModel: NSObject, CLLocationManagerDelegate {
    var date = Date()
    var location: CLLocation?
    var segments: [TemporalHour] = []
    private let locationManager = CLLocationManager()

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.requestWhenInUseAuthorization()
        locationManager.requestLocation()
    }

    struct TemporalHour: Identifiable {
        let id = UUID()
        let label: String
        let start: Date
        let end: Date
        let lengthMinutes: Double
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let loc = locations.last {
            self.location = loc
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Location error: \(error)")
    }

    func fetchSunData() async {
        guard let location = self.location else {
            print("No location yet.")
            return
        }
        do {
            let weather = try await WeatherService.shared.weather(for: location)
            guard let astro = weather.dailyForecast.first(where: { Calendar.current.isDate($0.date, inSameDayAs: date) }) else {
                return
            }

            guard let sunrise = astro.sun.sunrise, let sunset = astro.sun.sunset else { return }

            let nextDay = Calendar.current.date(byAdding: .day, value: 1, to: date)!
            let nextWeather = try await WeatherService.shared.weather(for: location)
            let nextAstro = nextWeather.dailyForecast.first(where: { Calendar.current.isDate($0.date, inSameDayAs: nextDay) })
            let nextSunrise = nextAstro?.sun.sunrise ?? sunrise.addingTimeInterval(24 * 3600)

            let dayDuration = sunset.timeIntervalSince(sunrise)
            let dayHour = dayDuration / 12.0

            let nightDuration = nextSunrise.timeIntervalSince(sunset)
            let nightHour = nightDuration / 12.0

            var newSegments: [TemporalHour] = []

            for i in 0..<12 {
                let start = sunrise.addingTimeInterval(Double(i) * dayHour)
                let end = start.addingTimeInterval(dayHour)
                newSegments.append(.init(label: "Day Hour \(i+1)", start: start, end: end, lengthMinutes: dayHour / 60))
            }

            for i in 0..<12 {
                let start = sunset.addingTimeInterval(Double(i) * nightHour)
                let end = start.addingTimeInterval(nightHour)
                newSegments.append(.init(label: "Night Hour \(i+1)", start: start, end: end, lengthMinutes: nightHour / 60))
            }

            self.segments = newSegments
        } catch {
            print("WeatherKit error: \(error)")
        }
    }
}

struct ContentView: View {
    @State private var vm = SunHoursViewModel()
    
    var body: some View {
        NavigationView {
            VStack {
                DatePicker("Select Date", selection: $vm.date, displayedComponents: .date)
                    .padding()
                
                Button("Fetch Sun Data") {
                    Task { await vm.fetchSunData() }
                }
                .buttonStyle(.borderedProminent)
                
                List(vm.segments) { seg in
                    VStack(alignment: .leading) {
                        Text(seg.label).bold()
                        Text("Start: \(seg.start.formatted(date: .omitted, time: .shortened))")
                        Text("End: \(seg.end.formatted(date: .omitted, time: .shortened))")
                        Text("Length: \(String(format: "%.1f", seg.lengthMinutes)) min")
                    }
                }
            }
            .navigationTitle("Temporal Hours")
        }
    }
}

@main
struct TemporalHoursApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

#Preview {
    ContentView()
        .preferredColorScheme(.dark)
}
