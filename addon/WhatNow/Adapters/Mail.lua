local _, app = ...
local Mail = {}
app.Mail = Mail
local E, F = app.Evidence, app.Forever
local read, field = F.read, F.field
local maxCopper = 9007199254740991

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
    local kind, gross, deposit, fee = read(function()
        local kind, _, _, gross, _, deposit, fee = GetInboxInvoiceInfo(index)
        return kind, gross, deposit, fee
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
    return { gross = gross, fee = fee, net = net, deposit = deposit, settlement = settlement, ready = ready }
end

local function sameInvoice(first, second)
    if not first or not second then return first == second end
    return first.ready == second.ready and first.gross == second.gross
        and first.fee == second.fee and first.deposit == second.deposit
end

function Mail.observe(context, event)
    if event == "MAIL_SHOW" then
        context.mail = {}
    elseif event == "MAIL_CLOSED" then
        context.mail = nil
    elseif event == "MAIL_SUCCESS" and context.mail and context.farm then
        context.farm.externalCash = true
    end
end

function Mail.capture(snapshot, state, context, refresh)
    local session = context.mail
    if not session or state.prefs.goal ~= "gold" or app.State.isPaused(state) or context.farm then return end
    session.safe = E.value(snapshot, "unsafe") == false
    if session.safe then snapshot.saleInvoice = invoice() end
    session.shown = snapshot.saleInvoice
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
