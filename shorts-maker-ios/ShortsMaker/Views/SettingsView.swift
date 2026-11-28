import SwiftUI

/// 웹앱 서버 주소를 넣는 곳. 주소가 없으면 샘플 모드로 동작해요.
struct SettingsView: View {
    @Environment(APIClient.self) private var api
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("예: shorts-maker.vercel.app", text: $address)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("서버 주소")
                } footer: {
                    Text("Vercel에 올린 숏폼 메이커 웹앱 주소를 넣으면 AI가 보기와 대본, 그림을 만들어요. 시뮬레이터에서는 내 Mac에서 켠 서버(http://localhost:3000)도 쓸 수 있어요.")
                }

                Section("연결 상태") {
                    if api.isChecking {
                        HStack { ProgressView(); Text("확인하는 중…") }
                    } else {
                        LabeledContent("대본 AI (Claude)", value: api.status.ai ? "연결됨" : "연결 안 됨")
                        LabeledContent("이미지 AI", value: api.status.image ? "연결됨" : "연결 안 됨")
                    }
                    Button("연결 확인") {
                        api.serverURL = address
                        Task { await api.refreshStatus() }
                    }
                }
            }
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") {
                        api.serverURL = address
                        Task { await api.refreshStatus() }
                        dismiss()
                    }
                }
            }
            .onAppear { address = api.serverURL }
        }
    }
}
