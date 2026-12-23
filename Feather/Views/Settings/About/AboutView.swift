//
//  AboutView.swift
//  Feather
//
//  Created by samara on 30.04.2025.
//

import SwiftUI
import NimbleViews

// MARK: - View
struct AboutView: View {
	// MARK: Body
	var body: some View {
		NBList(.localized("About")) {
			Section {
				VStack {
					FRAppIconView(size: 72)
					
					Text(Bundle.main.exec)
						.font(.largeTitle)
						.bold()
						.foregroundStyle(Color.accentColor)
					
					HStack(spacing: 4) {
						Text(.localized("Version"))
						Text(Bundle.main.version)
					}
					.font(.footnote)
					.foregroundStyle(.secondary)
				}
			}
			.frame(maxWidth: .infinity)
			.listRowBackground(EmptyView())
			
			NBSection(.localized("Credits")) {
				Button {
					UIApplication.open("https://guns.lol/flooxy")
				} label: {
					HStack(spacing: 12) {
						if let avatar = Self.avatar {
							Image(uiImage: avatar)
								.resizable()
								.scaledToFill()
								.frame(width: 45, height: 45)
								.clipShape(Circle())
						}
						VStack(alignment: .leading) {
							Text("Floxxy")
								.font(.headline)
								.foregroundStyle(.primary)
							Text("Developer")
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
						Spacer()
						Image(systemName: "arrow.up.right")
							.foregroundColor(.secondary.opacity(0.65))
					}
				}
				
				Text("Basé sur Feather (GPL-3.0)")
					.font(.footnote)
					.foregroundStyle(.secondary)
			}
		}
	}
	
	// Image de profil intégrée
	private static let avatar: UIImage? = Data(base64Encoded: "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").flatMap(UIImage.init(data:))
}
