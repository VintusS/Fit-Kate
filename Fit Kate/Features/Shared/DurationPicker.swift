import SwiftUI

enum DurationPickerComponents {
    case minutesSeconds
    case hoursMinutesSeconds
}

struct DurationPickerRow: View {
    @Environment(\.locale) private var locale
    let label: LocalizedStringKey
    @Binding var seconds: Int
    let range: ClosedRange<Int>
    var components: DurationPickerComponents = .minutesSeconds

    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented = true
        } label: {
            LabeledContent {
                HStack(spacing: 7) {
                    Text(DurationFormatter.compact(seconds, locale: locale))
                        .monospacedDigit()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            } label: {
                Text(label)
            }
        }
        .foregroundStyle(.primary)
        .sheet(isPresented: $isPresented) {
            DurationWheelSheet(
                label: label,
                seconds: $seconds,
                range: range,
                components: components
            )
            .presentationDetents([.height(350)])
        }
    }
}

struct MinutePickerRow: View {
    let label: LocalizedStringKey
    @Binding var minutes: Int
    let range: ClosedRange<Int>

    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented = true
        } label: {
            LabeledContent {
                HStack(spacing: 7) {
                    Text("\(minutes) min")
                        .monospacedDigit()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            } label: {
                Text(label)
            }
        }
        .foregroundStyle(.primary)
        .sheet(isPresented: $isPresented) {
            NavigationStack {
                HStack(spacing: 0) {
                    Picker("Minutes", selection: $minutes) {
                        ForEach(range, id: \.self) { value in
                            Text("\(value)").tag(value)
                        }
                    }
                    .pickerStyle(.wheel)
                    Text("min")
                        .foregroundStyle(.secondary)
                        .padding(.trailing, 24)
                }
                .navigationTitle(label)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { isPresented = false }
                    }
                }
            }
            .presentationDetents([.height(350)])
        }
    }
}

private struct DurationWheelSheet: View {
    @Environment(\.dismiss) private var dismiss

    let label: LocalizedStringKey
    @Binding var seconds: Int
    let range: ClosedRange<Int>
    let components: DurationPickerComponents

    var body: some View {
        NavigationStack {
            HStack(spacing: 0) {
                if components == .hoursMinutesSeconds {
                    wheel("Hours", selection: hoursBinding, values: 0...maxHours)
                    unit("hr")
                }
                wheel("Minutes", selection: minutesBinding, values: 0...maxMinutes)
                unit("min")
                wheel("Seconds", selection: secondsBinding, values: 0...59)
                unit("sec")
            }
            .padding(.horizontal, 12)
            .navigationTitle(label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear {
            seconds = clamped(seconds)
        }
    }

    private var maxHours: Int {
        range.upperBound / 3_600
    }

    private var maxMinutes: Int {
        components == .hoursMinutesSeconds ? 59 : range.upperBound / 60
    }

    private var hoursBinding: Binding<Int> {
        Binding(
            get: { seconds / 3_600 },
            set: { newValue in
                let remainder = seconds % 3_600
                seconds = clamped(newValue * 3_600 + remainder)
            }
        )
    }

    private var minutesBinding: Binding<Int> {
        Binding(
            get: {
                components == .hoursMinutesSeconds
                    ? (seconds % 3_600) / 60
                    : seconds / 60
            },
            set: { newValue in
                let hours = components == .hoursMinutesSeconds ? seconds / 3_600 : 0
                let remainder = seconds % 60
                seconds = clamped(hours * 3_600 + newValue * 60 + remainder)
            }
        )
    }

    private var secondsBinding: Binding<Int> {
        Binding(
            get: { seconds % 60 },
            set: { newValue in
                seconds = clamped((seconds / 60) * 60 + newValue)
            }
        )
    }

    private func clamped(_ value: Int) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }

    private func wheel(
        _ title: LocalizedStringKey,
        selection: Binding<Int>,
        values: ClosedRange<Int>
    ) -> some View {
        Picker(title, selection: selection) {
            ForEach(values, id: \.self) { value in
                Text(String(format: "%02d", value)).tag(value)
            }
        }
        .pickerStyle(.wheel)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private func unit(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(width: 28)
    }
}
