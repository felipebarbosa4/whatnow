local _, app = ...
local Mail = {}
app.Mail = Mail
local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local maxCopper = 9007199254740991
local mailPerPage, maxInbox, maxAttachments = 7, 100, 16

Mail.events = {
    MAIL_SHOW = true,
    MAIL_CLOSED = true,
    MAIL_INBOX_UPDATE = true,
    CLOSE_INBOX_ITEM = true,
    MAIL_SUCCESS = true,
    MAIL_FAILED = true,
}

local function visible(frame)
    return read(field(frame, "IsVisible", "function"), frame) == true
end

local function copper(value)
    return E.integer(value) and value <= maxCopper
end

local function invoice()
    if not visible(F.plain(MailFrame)) or not visible(F.plain(OpenMailFrame))
        or not visible(F.plain(OpenMailInvoiceFrame)) then return end
    local index = field(F.plain(InboxFrame), "openMailID", "number")
    if not E.integer(index) or index == 0
        or read(C_Mail and C_Mail.IsCommandPending) ~= false then return end
    local kind, gross, deposit, fee, name, quantity = read(function()
        local kind, name, _, gross, _, deposit, fee, _, _, _, quantity = GetInboxInvoiceInfo(index)
        return kind, gross, deposit, fee, name, quantity
    end)
    if (kind ~= "seller" and kind ~= "seller_temp_invoice")
        or not copper(gross) or gross == 0 or not copper(deposit) or not copper(fee) or fee > gross then return end
    local net = gross - fee
    if deposit > maxCopper - net then return end
    local attached, cod = read(function()
        local _, _, _, _, money, cod = GetInboxHeaderInfo(index)
        return money, cod
    end)
    if cod ~= 0 then return end
    local ready = kind == "seller"
    local settlement = net + deposit
    if ready and settlement == 0 then return end
    if attached ~= (ready and settlement or 0)
        or read(C_Mail.HasInboxMoney, index) ~= ready then return end
    return { gross = gross, fee = fee, net = net, deposit = deposit, settlement = settlement, ready = ready,
        index = index, itemName = F.name(name), quantity = E.integer(quantity) and quantity > 0 and quantity or nil }
end

local function sameInvoice(first, second)
    if not first or not second then return first == second end
    return first.ready == second.ready and first.gross == second.gross
        and first.fee == second.fee and first.deposit == second.deposit and first.index == second.index
        and first.itemName == second.itemName and first.quantity == second.quantity
end

local function inboxView()
    local inbox = F.plain(InboxFrame)
    local open = visible(F.plain(MailFrame)) and visible(inbox)
    local letter = open and visible(F.plain(OpenMailFrame)) and field(inbox, "openMailID", "number")
    return open, letter or 0, open and read(C_Mail and C_Mail.IsCommandPending)
end

local function matchingAttachment(index, pattern)
    local cod, attachments = read(function()
        local _, _, _, _, _, cost, _, count = GetInboxHeaderInfo(index)
        return cost, count
    end)
    if cod ~= 0 or not E.integer(attachments) or attachments == 0
        or read(function() return (GetInboxInvoiceInfo(index)) end) ~= "buyer" then return end
    for slot = 1, maxAttachments do
        if read(HasInboxItem, index, slot) == true then
            local item, quantity, currency = read(function()
                local _, id, _, count, _, _, isCurrency = GetInboxItem(index, slot)
                return id, count, isCurrency
            end)
            if item == pattern and E.integer(quantity) and quantity > 0 and currency == false then return true end
        end
    end
end

local function patternLetter(pattern, openLetter)
    local count = read(GetInboxNumItems)
    if not E.integer(count) or count > maxInbox then return end
    local atOpenLetter = E.integer(openLetter) and openLetter > 0 and openLetter <= count
    if atOpenLetter and matchingAttachment(openLetter, pattern) then return openLetter end
    for index = 1, count do
        if index ~= openLetter and matchingAttachment(index, pattern) then return index end
    end
end

local function watchInbox(context, session, open, letter, pending, refresh)
    session.patternView = { open = open, letter = letter, pending = pending }
    if session.watchingPattern or not (C_Timer and C_Timer.After) then return end
    session.watchingPattern = true
    local function check()
        local previous = session.patternView
        if context.mail ~= session or not previous then
            session.watchingPattern = false
            return
        end
        local inboxOpen, openLetter, commandPending = inboxView()
        if inboxOpen ~= previous.open or openLetter ~= previous.letter or commandPending ~= previous.pending then
            session.watchingPattern = false
            refresh()
        else
            C_Timer.After(1, check)
        end
    end
    C_Timer.After(1, check)
end

local function nearestMailbox(snapshot)
    local position, faction = E.value(snapshot, "position"), E.value(snapshot, "faction")
    if not position or not faction then return end
    local nearest, point, best = nil, nil, app.Routes.serviceRange
    for _, stop in ipairs(app.Pack.recipeShopping.mailboxes) do
        if stop.map == position.map and stop.faction == faction then
            local approach = F.mapPoint(stop.map, stop.x, stop.y)
            local distance = app.Routes.distance(position, approach)
            if distance and distance <= best then nearest, point, best = stop, approach, distance end
        end
    end
    return nearest, point
end

function Mail.guidePattern(step, snapshot, context, refresh)
    if E.value(snapshot, "unsafe") ~= false then return end
    local session = context.mail
    if session and visible(F.plain(MailFrame)) then
        local open, letter, pending = inboxView()
        watchInbox(context, session, open, letter, pending, refresh)
        local index = open and pending == false and patternLetter(step.item, letter)
        if not index then return end
        if index ~= letter then
            local page, row = math.floor((index - 1) / mailPerPage) + 1, (index - 1) % mailPerPage + 1
            step.label = "Open pattern mail"
            step.shopping = "Inbox page " .. page .. ", row " .. row .. " contains the matching auction attachment."
        elseif app.Character.hasGeneralBagSpace() then
            step.label = "Take pattern"
            step.shopping = "Take the matching attachment into your bags."
        else
            step.label = "Check bag space"
            step.shopping = "The matching attachment is open. Check for room in your regular bags."
        end
        return
    end
    local mailbox, point = nearestMailbox(snapshot)
    if mailbox then
        step.destination, step.travelLabel = mailbox.name, "Find mailbox"
        step.point, step.worldPin = point, point
        step.shopping = "Check this mailbox for " .. step.itemName .. "."
    end
end

function Mail.observe(context, event)
    if event == "MAIL_SHOW" then
        context.mail = {}
    elseif event == "MAIL_CLOSED" then
        context.mail = nil
    elseif event == "MAIL_SUCCESS" and context.mail and context.farm then
        context.farm.externalCash = true
    end
    if context.mail and (event == "MAIL_INBOX_UPDATE" or event == "CLOSE_INBOX_ITEM"
        or event == "MAIL_SUCCESS" or event == "MAIL_FAILED") then context.mail.farmSettlement = nil end
end

function Mail.capture(snapshot, state, context, refresh)
    local session = context.mail
    if session then session.patternView = nil end
    if not session or state.prefs.goal ~= "gold" or app.State.isPaused(state) or context.farm then return end
    session.safe = E.value(snapshot, "unsafe") == false
    if session.safe then snapshot.saleInvoice = invoice() end
    session.shown = snapshot.saleInvoice
    local settlement = session.farmSettlement
    if settlement and sameInvoice(settlement.invoice, snapshot.saleInvoice) then
        snapshot.farmSettlement = settlement.reason
    else
        session.farmSettlement = nil
    end
    if session.watching or not (C_Timer and C_Timer.After) then return end

    -- Clicking between open letters does not always produce a mailbox event.
    session.watching = true
    local function verifyOpenInvoice()
        if context.mail ~= session or state.prefs.goal ~= "gold" or app.State.isPaused(state) or context.farm then
            session.watching = false
            return
        end
        if session.safe and not sameInvoice(session.shown, invoice()) then
            session.watching = false
            refresh()
        else
            C_Timer.After(1, verifyOpenInvoice)
        end
    end
    C_Timer.After(1, verifyOpenInvoice)
end
