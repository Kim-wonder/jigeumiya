import SwiftUI

/// 빌드 파이프라인 확인용 첫 화면. PoC 단계에서 테스트 화면으로 바뀐다.
struct ContentView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "alarm.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
            Text("지금이야")
                .font(.largeTitle.bold())
            Text("빌드 확인용 화면")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
