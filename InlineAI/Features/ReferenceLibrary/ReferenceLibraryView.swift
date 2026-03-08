import SwiftUI

struct ReferenceLibraryView: View {
    @Bindable var viewModel: ReferenceLibraryViewModel

    var body: some View {
        VStack(spacing: 0) {
            header
            draftControls
            savedPresetsSection

            if viewModel.isLoading && !viewModel.hasDocuments {
                ProgressView("Loading references...")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(24)
            } else if !viewModel.hasDocuments {
                ContentUnavailableView(
                    "No References Yet",
                    systemImage: "books.vertical",
                    description: Text("Imported files, current document context, and pinned references will appear here.")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        if let actionMessage = viewModel.actionMessage, !actionMessage.isEmpty {
                            Text(actionMessage)
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        }

                        if !viewModel.pinnedRows.isEmpty {
                            section(title: "Pinned", rows: viewModel.pinnedRows)
                        }
                        if !viewModel.importedRows.isEmpty {
                            section(title: "Imported Files", rows: viewModel.importedRows)
                        }
                        if !viewModel.recentRows.isEmpty {
                            section(title: "Recent Context", rows: viewModel.recentRows)
                        }
                    }
                    .padding(16)
                }
            }
        }
        .frame(minWidth: 520, minHeight: 420)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.96, green: 0.95, blue: 0.91),
                    Color(red: 0.90, green: 0.92, blue: 0.87)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .onAppear {
            viewModel.reload()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Reference Library")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Text("Pinned, imported, and recent document context for inline work.")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(viewModel.isImporting ? "Importing..." : "Import File") {
                viewModel.importReferenceDocument()
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(viewModel.isImporting)

            Button("Refresh") {
                viewModel.reload()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
        }
        .padding(16)
        .background(.ultraThinMaterial)
    }

    private var draftControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                TextField("Focus query", text: $viewModel.draftFocusQuery)
                    .textFieldStyle(.roundedBorder)

                TextField("Preset name", text: $viewModel.draftPresetName)
                    .textFieldStyle(.roundedBorder)
            }

            HStack(spacing: 10) {
                Text(viewModel.selectedRows.isEmpty ? "No references selected" : "\(viewModel.selectedRows.count) references selected")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)

                Spacer()

                Button("Save Preset") {
                    viewModel.saveSelectedAsPreset()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(!viewModel.canSavePreset)

                Button("Prepare Popup") {
                    viewModel.preparePopupHandoff()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .disabled(!viewModel.canPreparePopup)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 8)
        .background(.ultraThinMaterial)
    }

    private var savedPresetsSection: some View {
        Group {
            if !viewModel.savedReferenceFocusPresets.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Saved presets")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }

                    HStack(spacing: 10) {
                        TextField("Search presets", text: $viewModel.presetSearchText)
                            .textFieldStyle(.roundedBorder)

                        Picker("Sort", selection: $viewModel.presetSortOrder) {
                            ForEach(ReferenceLibraryViewModel.PresetSortOrder.allCases) { order in
                                Text(order.displayName).tag(order)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 220)
                    }
                    .padding(.horizontal, 16)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(viewModel.filteredSavedReferenceFocusPresets, id: \.id) { preset in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(preset.name)
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .lineLimit(1)

                                    Text(preset.query.isEmpty ? "No focus query" : preset.query)
                                        .font(.system(size: 10, weight: .medium, design: .rounded))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)

                                    Text(preset.references.map { "@\($0.handle)" }.joined(separator: " "))
                                        .font(.system(size: 10, weight: .regular, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)

                                    HStack(spacing: 6) {
                                        Button("Use") {
                                            viewModel.applySavedPresetToDraft(preset.id)
                                        }
                                        .buttonStyle(.bordered)
                                        .controlSize(.small)

                                        Button("Queue") {
                                            viewModel.queueSavedPresetForPopup(preset.id)
                                        }
                                        .buttonStyle(.borderedProminent)
                                        .controlSize(.small)

                                        Button(role: .destructive) {
                                            viewModel.deleteSavedPreset(preset.id)
                                        } label: {
                                            Image(systemName: "trash")
                                        }
                                        .buttonStyle(.borderless)
                                        .controlSize(.small)
                                    }
                                }
                                .padding(10)
                                .frame(width: 220, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .fill(Color.white.opacity(0.72))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(Color.black.opacity(0.06), lineWidth: 1)
                                )
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.top, 4)
                .padding(.bottom, 12)
                .background(.ultraThinMaterial)
            }
        }
    }

    private func section(title: String, rows: [ReferenceLibraryViewModel.RowModel]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)

            ForEach(rows) { row in
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Text(row.title)
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            Text(row.kindLabel.uppercased())
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.black.opacity(0.08), in: Capsule())
                        }

                        Text(row.subtitle)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(2)

                        HStack(spacing: 10) {
                            Text(row.handle)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(Color(red: 0.28, green: 0.33, blue: 0.17))

                            Text("Used \(row.lastUsedLabel)")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        }

                        if let sourcePath = row.sourcePath {
                            Text(sourcePath)
                                .font(.system(size: 10, weight: .regular, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 12)

                    VStack(alignment: .trailing, spacing: 8) {
                        Button(viewModel.isSelected(row.id) ? "Selected" : "Select") {
                            viewModel.toggleSelection(row.id)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        Button("Copy Handle") {
                            viewModel.copyHandle(row.id)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(row.isPinned ? "Unpin" : "Pin") {
                            viewModel.togglePinned(row.id)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(
                            viewModel.isSelected(row.id)
                                ? Color(red: 0.84, green: 0.89, blue: 0.78)
                                : Color.white.opacity(0.72)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(
                            viewModel.isSelected(row.id)
                                ? Color(red: 0.35, green: 0.44, blue: 0.20)
                                : Color.black.opacity(0.06),
                            lineWidth: 1
                        )
                )
            }
        }
    }
}
