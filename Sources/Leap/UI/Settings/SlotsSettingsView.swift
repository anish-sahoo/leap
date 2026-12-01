import AppKit

/// Slots page: the table of hotkey slots with add / edit / remove and
/// drag-to-reorder.
@MainActor
final class SlotsSettingsView: NSView, NSTableViewDataSource, NSTableViewDelegate {
    private(set) var slots: [Slot] = []
    /// Shared modifier the loaded slots are stored with (General ▸ Hotkey as
    /// loaded). Saving moves them to `liveModifier`.
    var modifier = "alt"
    /// General ▸ Hotkey as currently picked (maybe not saved yet). Cards and the
    /// editor show and check keys with it.
    var liveModifier = "alt" {
        didSet { table.reloadData() }
    }

    private var activeSheet: SlotEditorSheet?
    private let table = NSTableView()

    override init(frame: NSRect) {
        super.init(frame: frame)
        build()
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not supported")
    }

    func load(_ slots: [Slot]) {
        self.slots = slots
        table.reloadData()
    }

    // MARK: - Layout

    private func build() {
        table.dataSource = self
        table.delegate = self
        table.style = .plain
        table.headerView = nil
        table.rowHeight = 56
        table.intercellSpacing = NSSize(width: 0, height: 8)
        table.backgroundColor = .clear
        table.selectionHighlightStyle = .none
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.target = self
        table.doubleAction = #selector(editClicked)
        table.registerForDraggedTypes([Self.rowType])
        table.setDraggingSourceOperationMask(.move, forLocal: true)
        // A plain insertion line: the sliding .gap style moves cards under the
        // pointer, which fights the "drop over a card" targeting below.
        table.draggingDestinationFeedbackStyle = .regular
        let column = NSTableColumn(identifier: .init("slot"))
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        scroll.documentView = table
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true

        SettingsStyle.layoutPage(self, [
            SettingsStyle.header("Slots"),
            SettingsStyle.footnote("Drag a slot to reorder it."),
            scroll,
        ], fill: scroll)
    }

    /// "Add Slot" button; the settings window puts it in its bottom bar.
    func makeAddButton() -> NSButton {
        SettingsStyle.button("Add Slot", symbol: "plus", target: self, action: #selector(addSlot))
    }

    // MARK: - Row editing

    @objc private func addSlot() {
        presentEditor(slot: nil) { [weak self] new in
            guard let self, let new else { return }
            slots.append(new)
            table.reloadData()
        }
    }

    @objc private func editClicked() {
        edit(at: table.clickedRow)
    }

    private func edit(at row: Int) {
        guard slots.indices.contains(row) else { return }
        presentEditor(slot: slots[row]) { [weak self] edited in
            guard let self, let edited, slots.indices.contains(row) else { return }
            slots[row] = edited
            table.reloadData()
        }
    }

    private func confirmRemove(at row: Int) {
        guard slots.indices.contains(row), let window else { return }
        let alert = NSAlert()
        alert.messageText = "Delete “\(slots[row].displayName)”?"
        alert.informativeText = "Its shortcut will stop working once you save."
        alert.addButton(withTitle: "Delete").hasDestructiveAction = true
        alert.addButton(withTitle: "Cancel")
        let id = slots[row].id
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self,
                  let index = index(of: id) else { return }
            slots.remove(at: index)
            table.reloadData()
        }
    }

    private func presentEditor(slot: Slot?, completion: @escaping (Slot?) -> Void) {
        guard let window else { return }
        let taken = Dictionary(
            slots.filter { $0.id != slot?.id }
                .map { (SlotKeys.key(of: $0.hotkey), $0.displayName) },
            uniquingKeysWith: { first, _ in first }
        )
        let sheet = SlotEditorSheet(
            slot: slot,
            modifier: modifier,
            liveModifier: liveModifier,
            takenKeys: taken
        )
        activeSheet = sheet
        sheet.present(over: window) { [weak self] result in
            self?.activeSheet = nil
            completion(result)
        }
    }

    // MARK: - Table

    func numberOfRows(in _: NSTableView) -> Int {
        slots.count
    }

    func tableView(_: NSTableView, viewFor _: NSTableColumn?, row: Int) -> NSView? {
        guard slots.indices.contains(row) else { return nil }
        let id = slots[row].id
        // Look the slot up by id at click time; rows shift after a reorder.
        let slot = slots[row]
        return SlotCardView(
            slot: slot,
            keyLabel: Hotkey.symbols(for: SlotKeys.retarget(
                slot.hotkey,
                from: modifier,
                to: liveModifier
            )),
            onEdit: { [weak self] in self?.edit(at: self?.index(of: id) ?? -1) },
            onDelete: { [weak self] in self?.confirmRemove(at: self?.index(of: id) ?? -1) }
        )
    }

    private func index(of id: String) -> Int? {
        slots.firstIndex { $0.id == id }
    }
}

// MARK: - Drag to reorder

extension SlotsSettingsView {
    private static let rowType = NSPasteboard.PasteboardType("dev.leap.slot-row")

    func tableView(_: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        let item = NSPasteboardItem()
        item.setString(String(row), forType: Self.rowType)
        return item
    }

    /// Drag a snapshot of the card from exactly where it sits, so it doesn't
    /// jump away from the cursor when the drag starts.
    func tableView(
        _ tableView: NSTableView,
        draggingSession session: NSDraggingSession,
        willBeginAt _: NSPoint,
        forRowIndexes rows: IndexSet
    ) {
        guard let row = rows.first,
              let card = tableView.view(atColumn: 0, row: row, makeIfNecessary: false),
              let rep = card.bitmapImageRepForCachingDisplay(in: card.bounds) else { return }
        card.cacheDisplay(in: card.bounds, to: rep)
        let image = NSImage(size: card.bounds.size)
        image.addRepresentation(rep)
        let frame = tableView.convert(card.bounds, from: card)
        session.enumerateDraggingItems(
            options: [],
            for: tableView,
            classes: [NSPasteboardItem.self],
            searchOptions: [:]
        ) { item, _, _ in
            item.setDraggingFrame(frame, contents: image)
        }
    }

    /// Dropping over a card takes that card's place (the cards between shift by
    /// one), whichever half of it the pointer is in. Between cards, the usual
    /// insert-above rule applies.
    func tableView(
        _ tableView: NSTableView,
        validateDrop info: NSDraggingInfo,
        proposedRow _: Int,
        proposedDropOperation _: NSTableView.DropOperation
    ) -> NSDragOperation {
        guard info.draggingSource as? NSTableView === tableView,
              let source = Self.sourceRow(info) else { return [] }
        let over = tableView.row(at: tableView.convert(info.draggingLocation, from: nil))
        if over >= 0 {
            guard over != source else { return [] }
            tableView.setDropRow(over < source ? over : over + 1, dropOperation: .above)
        }
        return .move
    }

    private static func sourceRow(_ info: NSDraggingInfo) -> Int? {
        info.draggingPasteboard.pasteboardItems?.first?.string(forType: rowType).flatMap(Int.init)
    }

    func tableView(
        _ tableView: NSTableView,
        acceptDrop info: NSDraggingInfo,
        row: Int,
        dropOperation _: NSTableView.DropOperation
    ) -> Bool {
        guard let source = Self.sourceRow(info),
              slots.indices.contains(source) else { return false }
        let destination = source < row ? row - 1 : row
        guard destination != source else { return false }
        slots.insert(slots.remove(at: source), at: destination)
        tableView.beginUpdates()
        tableView.moveRow(at: source, to: destination)
        tableView.endUpdates()
        return true
    }
}
