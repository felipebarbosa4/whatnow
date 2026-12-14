local _, app = ...
local Locale = { language = "enUS", portuguese = {}, templates = {} }
app.Locale = Locale

function Locale.use(clientLocale, preference)
    Locale.client = type(clientLocale) == "string" and clientLocale:match("^[a-z][a-z][A-Z][A-Z]$") and clientLocale or "unknown"
    Locale.mode = "auto"
    if preference == "ptBR" or preference == "enUS" then
        Locale.language = preference
        Locale.mode = "manual"
        return
    end
    Locale.language = clientLocale == "ptBR" and "ptBR" or "enUS"
end

local function literalPattern(text)
    return (text:gsub("([^%w])", "%%%1"))
end

local captures = { s = "(.+)", d = "(%d+)", i = "(-?%d+)" }

function Locale.registerPortuguese(messages, templates)
    for english, translated in pairs(messages) do Locale.portuguese[english] = translated end
    if not templates then return end
    for _, template in ipairs(templates) do
        local sections, start = {}, 1
        for index, kind, after in template[1]:gmatch("()%%([sdi])()") do
            sections[#sections + 1] = literalPattern(template[1]:sub(start, index - 1))
            sections[#sections + 1] = captures[kind]
            start = after
        end
        sections[#sections + 1] = literalPattern(template[1]:sub(start))
        Locale.templates[#Locale.templates + 1] = { pattern = "^" .. table.concat(sections) .. "$", text = template[2] }
    end
end

local function duration(text)
    return text:match("^%d+ min$") or text:match("^%d+ sec$") or text:match("^%d+ min %d+ sec$")
end

local function translatedValue(value)
    if not value then return end
    if Locale.portuguese[value] then return Locale.portuguese[value] end
    local low, high = value:match("^(.+) to (.+)$")
    if low and duration(low) and duration(high) then return (low .. " a " .. high):gsub(" sec", " s") end
    if duration(value) then return (value:gsub(" sec", " s")) end
    return value
end

local function translatedLine(text)
    local translation = Locale.portuguese[text]
    if translation then return translation end
    local heading, command = text:match("^(.-)(%s+/whatnow .+)$")
    if heading and Locale.portuguese[heading] then return Locale.portuguese[heading] .. command end
    for _, template in ipairs(Locale.templates) do
        local values = { text:match(template.pattern) }
        if values[1] then
            return (template.text:gsub("{(%d+)}", function(index)
                return translatedValue(values[tonumber(index)])
            end))
        end
    end
    if duration(text) then return translatedValue(text) end
    return text
end

local function translatedParagraph(line)
    local exact = Locale.portuguese[line]
    if exact then return exact end
    -- Finish a known sentence before a template can capture the following one.
    for punctuation, nextSentence in line:gmatch("()[.!?]+%s+()") do
        local stop = line:find("%s", punctuation) - 1
        local first = line:sub(1, stop)
        local translated = translatedLine(first)
        if translated ~= first then
            return translated .. line:sub(stop + 1, nextSentence - 1) .. translatedParagraph(line:sub(nextSentence))
        end
    end
    local result = translatedLine(line)
    if result ~= line then return result end
    local sections, start = {}, 1
    for separator, nextPart in line:gmatch("() +· +()") do
        sections[#sections + 1] = translatedParagraph(line:sub(start, separator - 1))
        sections[#sections + 1] = line:sub(separator, nextPart - 1)
        start = nextPart
    end
    if start > 1 then
        sections[#sections + 1] = translatedParagraph(line:sub(start))
        return table.concat(sections)
    end
    while true do
        local punctuation, space = line:find("[.!?]+%s+", start)
        if not punctuation then break end
        local stop = line:find("%s", punctuation) - 1
        sections[#sections + 1] = translatedLine(line:sub(start, stop)) .. line:sub(stop + 1, space)
        start = space + 1
    end
    if #sections == 0 then return line end
    sections[#sections + 1] = translatedLine(line:sub(start))
    return table.concat(sections)
end

function Locale.text(text)
    if Locale.language ~= "ptBR" or type(text) ~= "string" or text == "" then return text end
    local translation = Locale.portuguese[text]
    if translation then return translation end
    return (text:gsub("[^\n]+", function(line)
        local color, title = line:match("^(|c%x%x%x%x%x%x%x%x)(.-)|r$")
        return color and (color .. translatedParagraph(title) .. "|r") or translatedParagraph(line)
    end))
end

function Locale.direction(direction)
    if Locale.language ~= "ptBR" then return direction end
    return direction and (direction:gsub("W", "O")) or direction
end

function Locale.cue(text)
    local translation = Locale.text(text)
    if translation == text then return text end
    local _, words = translation:gsub("%S+", "")
    return words <= 3 and translation or text
end
