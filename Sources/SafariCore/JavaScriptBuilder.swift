import Foundation

public enum JavaScriptBuilder {
    public static func eval(_ source: String, wrapAsJSON: Bool) -> String {
        #"""
        (() => {
          const source = \#(literal(source));
          const wrapAsJSON = \#(wrapAsJSON ? "true" : "false");
          const safeJSON = (value) => {
            if (value === undefined || value === null) return JSON.stringify({ value: null });
            try {
              return JSON.stringify({ value });
            } catch (error) {
              return JSON.stringify({ value: String(value), warning: "value was stringified because it was not JSON-serializable" });
            }
          };

          try {
            const value = (0, eval)(source);
            if (wrapAsJSON) return safeJSON(value);
            if (value === undefined || value === null) return "";
            if (typeof value === "string") return value;
            try { return JSON.stringify(value); } catch (_) { return String(value); }
          } catch (error) {
            return JSON.stringify({ ok: false, error: "javascript_error", message: String(error && error.message ? error.message : error) });
          }
        })()
        """#
    }

    public static func snapshot(tab: TabID, type: SnapshotType, maxElements: Int, maxText: Int) -> String {
        #"""
        (() => {
          \#(agentRuntime)
          return SafariCLI.snapshot({
            tab: \#(literal(tab.rawValue)),
            type: \#(literal(type.rawValue)),
            maxElements: \#(max(maxElements, 1)),
            maxText: \#(max(maxText, 1))
          });
        })()
        """#
    }

    public static func extract(tab: TabID, type: ExtractType, maxItems: Int, maxText: Int) -> String {
        #"""
        (() => {
          \#(agentRuntime)
          return SafariCLI.extract({
            tab: \#(literal(tab.rawValue)),
            type: \#(literal(type.rawValue)),
            maxItems: \#(max(maxItems, 1)),
            maxText: \#(max(maxText, 1))
          });
        })()
        """#
    }

    public static func findText(
        tab: TabID,
        text: String,
        match: TextMatchMode,
        maxItems: Int,
        linksOnly: Bool
    ) -> String {
        #"""
        (() => {
          \#(agentRuntime)
          return SafariCLI.findText({
            tab: \#(literal(tab.rawValue)),
            text: \#(literal(text)),
            match: \#(literal(match.rawValue)),
            maxItems: \#(max(maxItems, 1)),
            linksOnly: \#(linksOnly ? "true" : "false")
          });
        })()
        """#
    }

    public static func text(selector: String?, element: String?) -> String {
        #"""
        (() => {
          \#(agentRuntime)
          return SafariCLI.elementText({
            selector: \#(optionalLiteral(selector)),
            handle: \#(optionalLiteral(element))
          });
        })()
        """#
    }

    public static func html(selector: String?, element: String?) -> String {
        #"""
        (() => {
          \#(agentRuntime)
          return SafariCLI.elementHTML({
            selector: \#(optionalLiteral(selector)),
            handle: \#(optionalLiteral(element))
          });
        })()
        """#
    }

    public static func click(selector: String?, element: String?) -> String {
        #"""
        (() => {
          \#(agentRuntime)
          return SafariCLI.click({
            selector: \#(optionalLiteral(selector)),
            handle: \#(optionalLiteral(element))
          });
        })()
        """#
    }

    public static func type(selector: String?, element: String?, text: String, clear: Bool, submit: Bool) -> String {
        #"""
        (() => {
          \#(agentRuntime)
          return SafariCLI.typeText({
            selector: \#(optionalLiteral(selector)),
            handle: \#(optionalLiteral(element)),
            text: \#(literal(text)),
            clear: \#(clear ? "true" : "false"),
            submit: \#(submit ? "true" : "false")
          });
        })()
        """#
    }

    public static func waitCheck(_ condition: WaitCondition) -> String {
        switch condition {
        case .selector(let selector):
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ selector: \#(literal(selector)) });
            })()
            """#
        case .element(let handle):
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ handle: \#(literal(handle)) });
            })()
            """#
        case .urlContains(let value):
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ urlContains: \#(literal(value)) });
            })()
            """#
        case .titleContains(let value):
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ titleContains: \#(literal(value)) });
            })()
            """#
        case .text(let value):
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ text: \#(literal(value)) });
            })()
            """#
        case .loaded:
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ loaded: true });
            })()
            """#
        case .resultsChanged(let snapshotID):
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ resultsChanged: \#(literal(snapshotID)) });
            })()
            """#
        case .networkIdle(let idle):
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ networkIdle: \#(idle) });
            })()
            """#
        }
    }

    static func literal(_ value: String) -> String {
        let data = try! JSONEncoder().encode(value)
        return String(data: data, encoding: .utf8)!
    }

    private static func optionalLiteral(_ value: String?) -> String {
        value.map(literal) ?? "null"
    }

    private static let agentRuntime = #"""
    const SafariCLI = (() => {
      const state = window.__safariCliState ||= { nextHandle: 1, handles: {}, snapshots: {} };
      const MAX_SELECTOR_DEPTH = 6;

      const textOf = (node) => String(node?.innerText || node?.textContent || "").replace(/\s+/g, " ").trim();
      const compact = (value, max = 120) => {
        const text = String(value || "").replace(/\s+/g, " ").trim();
        return text.length > max ? text.slice(0, Math.max(0, max - 1)) + "…" : text;
      };
      const visible = (el) => {
        if (!el || el.nodeType !== 1) return false;
        const style = window.getComputedStyle(el);
        if (style.visibility === "hidden" || style.display === "none" || Number(style.opacity) === 0) return false;
        const rect = el.getBoundingClientRect();
        if (rect.width <= 0 || rect.height <= 0) return false;
        if (rect.bottom < 0 || rect.right < 0 || rect.top > window.innerHeight * 3 || rect.left > window.innerWidth * 3) return false;
        return true;
      };
      const cssEscape = (value) => {
        if (window.CSS && CSS.escape) return CSS.escape(value);
        return String(value).replace(/[^a-zA-Z0-9_-]/g, "\\$&");
      };
      const selectorFor = (el) => {
        if (!el || el.nodeType !== 1) return null;
        if (el.id) return "#" + cssEscape(el.id);
        const handle = el.getAttribute("data-safari-cli-id");
        if (handle) return "[data-safari-cli-id=\"" + cssEscape(handle) + "\"]";
        const testID = el.getAttribute("data-testid");
        if (testID) return el.tagName.toLowerCase() + "[data-testid=\"" + cssEscape(testID) + "\"]";

        const parts = [];
        let current = el;
        while (current && current.nodeType === 1 && current !== document.documentElement && parts.length < MAX_SELECTOR_DEPTH) {
          let part = current.tagName.toLowerCase();
          const parent = current.parentElement;
          if (parent) {
            const siblings = Array.from(parent.children).filter((sibling) => sibling.tagName === current.tagName);
            if (siblings.length > 1) part += ":nth-of-type(" + (siblings.indexOf(current) + 1) + ")";
          }
          parts.unshift(part);
          current = parent;
        }
        return parts.length ? parts.join(" > ") : null;
      };
      const labelFor = (el) => {
        if (!el) return "";
        const aria = el.getAttribute("aria-label") || el.getAttribute("title") || el.getAttribute("alt");
        if (aria) return compact(aria);
        if (el.labels && el.labels.length) return compact(Array.from(el.labels).map(textOf).join(" "));
        const id = el.getAttribute("id");
        if (id) {
          const label = document.querySelector("label[for=\"" + cssEscape(id) + "\"]");
          if (label) return compact(textOf(label));
        }
        const wrappingLabel = el.closest("label");
        if (wrappingLabel) return compact(textOf(wrappingLabel));
        if (el.getAttribute("placeholder")) return compact(el.getAttribute("placeholder"));
        return compact(textOf(el));
      };
      const roleFor = (el) => {
        const explicit = el.getAttribute("role");
        if (explicit) return explicit;
        const tag = el.tagName.toLowerCase();
        if (tag === "a") return "link";
        if (tag === "button") return "button";
        if (["input", "textarea", "select"].includes(tag) || el.isContentEditable) return "input";
        if (/^h[1-6]$/.test(tag)) return "heading";
        if (tag === "form") return "form";
        if (tag === "table") return "table";
        if (tag === "article") return "card";
        return "text";
      };
      const rectFor = (el) => {
        const rect = el.getBoundingClientRect();
        return {
          x: Math.round(rect.x),
          y: Math.round(rect.y),
          width: Math.round(rect.width),
          height: Math.round(rect.height)
        };
      };
      const ensureHandle = (el) => {
        if (!el || el.nodeType !== 1) return null;
        let handle = el.getAttribute("data-safari-cli-id");
        if (!handle) {
          handle = "e" + state.nextHandle++;
          el.setAttribute("data-safari-cli-id", handle);
        }
        state.handles[handle] = {
          element: el,
          selector: selectorFor(el),
          text: compact(textOf(el), 160),
          createdAt: Date.now()
        };
        return handle;
      };
      const elementJSON = (el, maxText = 120) => {
        const handle = ensureHandle(el);
        const tag = el.tagName.toLowerCase();
        const inputType = tag === "input" ? String(el.getAttribute("type") || "text").toLowerCase() : null;
        const role = roleFor(el);
        const editable = ["input", "textarea", "select"].includes(tag) || el.isContentEditable || ["input", "textbox", "combobox", "searchbox"].includes(role);
        const safeValue = inputType === "password" ? null : (editable && "value" in el ? compact(el.value, maxText) : null);
        const href = tag === "a" ? el.href : null;
        const text = compact(role === "input" ? labelFor(el) : textOf(el), maxText);
        const nextActions = [];
        if (role === "link") nextActions.push("open-link --element " + handle);
        if (role === "button" || role === "link") nextActions.push("click --element " + handle);
        if (editable) nextActions.push("type --element " + handle + " --text <text>");
        nextActions.push("text --element " + handle);
        return {
          handle,
          role,
          tag,
          text,
          name: compact(labelFor(el), maxText) || null,
          href,
          value: safeValue,
          placeholder: el.getAttribute("placeholder"),
          inputType,
          disabled: Boolean(el.disabled || el.getAttribute("aria-disabled") === "true"),
          rect: rectFor(el),
          selector: selectorFor(el),
          nextActions
        };
      };
      const pageInfo = () => ({
        title: document.title || "",
        url: location.href,
        readyState: document.readyState,
        textSignature: signature()
      });
      const signature = () => {
        const text = compact(document.body ? document.body.innerText : "", 2000);
        let hash = 0;
        for (let index = 0; index < text.length; index++) hash = ((hash << 5) - hash + text.charCodeAt(index)) | 0;
        return String(hash);
      };
      const interactiveSelector = [
        "a[href]",
        "button",
        "input",
        "textarea",
        "select",
        "[contenteditable=true]",
        "[role=button]",
        "[role=link]",
        "[role=textbox]",
        "[onclick]"
      ].join(",");
      const headingSelector = "h1,h2,h3,h4,h5,h6";
      const cardSelector = [
        "article",
        "[data-testid*=\"card\" i]",
        "[data-testid*=\"result\" i]",
        "[class*=\"card\" i]",
        "[class*=\"result\" i]",
        "[class*=\"listing\" i]",
        "li"
      ].join(",");
      const candidatesForType = (type) => {
        switch (type) {
        case "links": return Array.from(document.querySelectorAll("a[href]"));
        case "forms": return Array.from(document.querySelectorAll("form,input,textarea,select,[contenteditable=true]"));
        case "headings": return Array.from(document.querySelectorAll(headingSelector));
        case "interactive": return Array.from(document.querySelectorAll(interactiveSelector));
        case "cards": return Array.from(document.querySelectorAll(cardSelector)).filter((el) => textOf(el).length > 20);
        case "prices": return Array.from(document.querySelectorAll("body *")).filter((el) => /\$[\d,]+/.test(textOf(el)) && textOf(el).length < 300);
        default:
          return Array.from(document.querySelectorAll([interactiveSelector, headingSelector, cardSelector].join(",")));
        }
      };
      const uniqueVisible = (elements) => {
        const seen = new Set();
        const output = [];
        for (const el of elements) {
          if (!visible(el) || seen.has(el)) continue;
          seen.add(el);
          output.push(el);
        }
        return output;
      };
      const snapshot = ({ tab, type, maxElements, maxText }) => {
        const elements = uniqueVisible(candidatesForType(type)).slice(0, maxElements);
        const snapshotID = "s" + Date.now().toString(36);
        state.snapshots[snapshotID] = { signature: signature(), createdAt: Date.now(), url: location.href };
        return JSON.stringify({
          ok: true,
          tab,
          snapshotID,
          page: pageInfo(),
          items: elements.map((el) => elementJSON(el, maxText)),
          warnings: elements.length >= maxElements ? ["element limit reached; narrow with --type or increase --max-elements"] : [],
          nextActions: ["click --element <handle>", "type --element <handle> --text <text>", "extract --type cards"]
        });
      };
      const nearestCard = (el) => el.closest("article,[data-testid*=\"card\" i],[data-testid*=\"result\" i],[class*=\"card\" i],[class*=\"result\" i],[class*=\"listing\" i],li") || el;
      const priceFrom = (text) => {
        const matches = String(text || "").match(/\$[\d,]+(?:\.\d{2})?/g);
        return matches && matches.length ? matches[matches.length - 1] : null;
      };
      const ratingFrom = (text) => {
        const match = String(text || "").match(/(?:Scored\s*)?([0-9](?:\.[0-9])?)\s*(?:\/\s*10)?/i);
        return match ? match[1] : null;
      };
      const extractLinks = (maxItems, maxText) => uniqueVisible(Array.from(document.querySelectorAll("a[href]"))).slice(0, maxItems).map((el) => ({
        handle: ensureHandle(el),
        kind: "link",
        title: compact(labelFor(el), maxText),
        text: compact(textOf(el), maxText),
        href: el.href,
        price: null,
        rating: null,
        fields: null,
        rows: null,
        nextActions: ["open-link --element " + ensureHandle(el), "click --element " + ensureHandle(el)]
      }));
      const extractForms = (maxItems, maxText) => {
        const forms = Array.from(document.querySelectorAll("form")).filter(visible);
        const formItems = forms.map((form) => {
          const fields = Array.from(form.querySelectorAll("input,textarea,select,[contenteditable=true]")).filter(visible).slice(0, 50).map((field) => ({
            handle: ensureHandle(field),
            label: compact(labelFor(field), maxText),
            tag: field.tagName.toLowerCase(),
            inputType: field.tagName.toLowerCase() === "input" ? String(field.getAttribute("type") || "text").toLowerCase() : null,
            placeholder: field.getAttribute("placeholder"),
            value: String(field.getAttribute("type") || "").toLowerCase() === "password" ? null : compact(field.value || "", maxText),
            required: Boolean(field.required || field.getAttribute("aria-required") === "true")
          }));
          return {
            handle: ensureHandle(form),
            kind: "form",
            title: compact(labelFor(form) || textOf(form), maxText),
            text: compact(textOf(form), maxText),
            href: null,
            price: null,
            rating: null,
            fields,
            rows: null,
            nextActions: fields.map((field) => "type --element " + field.handle + " --text <text>")
          };
        });
        if (formItems.length) return formItems.slice(0, maxItems);
        return uniqueVisible(Array.from(document.querySelectorAll("input,textarea,select,[contenteditable=true]"))).slice(0, maxItems).map((field) => ({
          handle: ensureHandle(field),
          kind: "field",
          title: compact(labelFor(field), maxText),
          text: compact(textOf(field) || labelFor(field), maxText),
          href: null,
          price: null,
          rating: null,
          fields: [{
            handle: ensureHandle(field),
            label: compact(labelFor(field), maxText),
            tag: field.tagName.toLowerCase(),
            inputType: field.tagName.toLowerCase() === "input" ? String(field.getAttribute("type") || "text").toLowerCase() : null,
            placeholder: field.getAttribute("placeholder"),
            value: String(field.getAttribute("type") || "").toLowerCase() === "password" ? null : compact(field.value || "", maxText),
            required: Boolean(field.required || field.getAttribute("aria-required") === "true")
          }],
          rows: null,
          nextActions: ["type --element " + ensureHandle(field) + " --text <text>"]
        }));
      };
      const extractCards = (maxItems, maxText) => uniqueVisible(Array.from(document.querySelectorAll(cardSelector)))
        .filter((el) => textOf(el).length > 30)
        .slice(0, maxItems)
        .map((el) => {
          const text = textOf(el);
          const titleEl = el.querySelector("h1,h2,h3,h4,[data-testid*=\"title\" i],a[href]") || el;
          const link = el.querySelector("a[href]");
          return {
            handle: ensureHandle(el),
            kind: "card",
            title: compact(textOf(titleEl), maxText),
            text: compact(text, maxText * 3),
            href: link ? link.href : null,
            price: priceFrom(text),
            rating: ratingFrom(text),
            fields: null,
            rows: null,
            nextActions: link ? ["open-link --element " + ensureHandle(link), "click --element " + ensureHandle(el)] : ["click --element " + ensureHandle(el)]
          };
        });
      const extractPrices = (maxItems, maxText) => uniqueVisible(Array.from(document.querySelectorAll("body *")))
        .filter((el) => priceFrom(textOf(el)) && textOf(el).length < 500)
        .slice(0, maxItems)
        .map((el) => {
          const card = nearestCard(el);
          const text = textOf(card);
          return {
            handle: ensureHandle(card),
            kind: "price",
            title: compact(textOf(card.querySelector("h1,h2,h3,h4,a[href]") || card), maxText),
            text: compact(text, maxText * 2),
            href: card.querySelector("a[href]")?.href || null,
            price: priceFrom(textOf(el)),
            rating: ratingFrom(text),
            fields: null,
            rows: null,
            nextActions: ["text --element " + ensureHandle(card)]
          };
        });
      const extractTables = (maxItems, maxText) => uniqueVisible(Array.from(document.querySelectorAll("table"))).slice(0, maxItems).map((table) => {
        const headers = Array.from(table.querySelectorAll("th")).map((cell) => compact(textOf(cell), maxText));
        const rows = Array.from(table.querySelectorAll("tr")).slice(0, 25).map((row) => {
          const cells = Array.from(row.querySelectorAll("td,th")).map((cell) => compact(textOf(cell), maxText));
          const record = {};
          cells.forEach((cell, index) => { record[headers[index] || "col" + (index + 1)] = cell; });
          return record;
        });
        return {
          handle: ensureHandle(table),
          kind: "table",
          title: compact(textOf(table.querySelector("caption") || table), maxText),
          text: compact(textOf(table), maxText * 2),
          href: null,
          price: null,
          rating: null,
          fields: null,
          rows,
          nextActions: ["text --element " + ensureHandle(table)]
        };
      });
      const extract = ({ tab, type, maxItems, maxText }) => {
        let items;
        if (type === "links") items = extractLinks(maxItems, maxText);
        else if (type === "forms") items = extractForms(maxItems, maxText);
        else if (type === "cards") items = extractCards(maxItems, maxText);
        else if (type === "prices") items = extractPrices(maxItems, maxText);
        else if (type === "tables") items = extractTables(maxItems, maxText);
        else items = [];
        return JSON.stringify({
          ok: true,
          tab,
          type,
          page: pageInfo(),
          items,
          warnings: items.length >= maxItems ? ["item limit reached; increase --max-items if needed"] : [],
          nextActions: ["snapshot --type interactive", "click --element <handle>", "open-link --element <handle>"]
        });
      };
      const resolveHandle = (handle) => {
        if (!handle) return null;
        const entry = state.handles[handle];
        if (entry && entry.element && document.contains(entry.element)) return entry.element;
        const byAttribute = document.querySelector("[data-safari-cli-id=\"" + cssEscape(handle) + "\"]");
        if (byAttribute) return byAttribute;
        if (entry && entry.selector) {
          try { return document.querySelector(entry.selector); } catch (_) {}
        }
        return null;
      };
      const resolveTarget = ({ selector, handle }) => {
        if (handle) {
          const element = resolveHandle(handle);
          return element ? { ok: true, element } : { ok: false, code: "element_not_found", message: "No element matched handle '" + handle + "'." };
        }
        if (selector) {
          let elements;
          try { elements = Array.from(document.querySelectorAll(selector)).filter(visible); }
          catch (error) { return { ok: false, code: "invalid_selector", message: String(error.message || error) }; }
          if (elements.length === 0) return { ok: false, code: "selector_not_found", message: "No element matched selector '" + selector + "'." };
          if (elements.length > 1) return { ok: false, code: "ambiguous_match", message: "Selector matched " + elements.length + " visible elements." };
          return { ok: true, element: elements[0] };
        }
        return { ok: true, element: document.body || document.documentElement };
      };
      const elementText = (target) => {
        const resolved = resolveTarget(target);
        if (!resolved.ok) return JSON.stringify({ ok: false, error: resolved.code, message: resolved.message });
        return JSON.stringify({ ok: true, selector: target.selector, element: target.handle, text: textOf(resolved.element) });
      };
      const elementHTML = (target) => {
        const resolved = resolveTarget(target);
        if (!resolved.ok) return JSON.stringify({ ok: false, error: resolved.code, message: resolved.message });
        const element = resolved.element;
        return JSON.stringify({ ok: true, selector: target.selector, element: target.handle, html: element === document.body ? document.documentElement.outerHTML : element.outerHTML });
      };
      const click = (target) => {
        const resolved = resolveTarget(target);
        if (!resolved.ok) return JSON.stringify({ ok: false, error: resolved.code, message: resolved.message });
        const element = resolved.element;
        element.scrollIntoView({ block: "center", inline: "center" });
        if (typeof element.focus === "function") element.focus();
        element.click();
        return JSON.stringify({ ok: true, selector: target.selector, element: target.handle || ensureHandle(element) });
      };
      const typeText = (target) => {
        const resolved = resolveTarget(target);
        if (!resolved.ok) return JSON.stringify({ ok: false, error: resolved.code, message: resolved.message });
        const element = resolved.element;
        element.scrollIntoView({ block: "center", inline: "center" });
        if (typeof element.focus === "function") element.focus();
        if ("value" in element) {
          const nextValue = target.clear ? target.text : String(element.value || "") + target.text;
          const descriptor = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(element), "value");
          if (descriptor && descriptor.set) descriptor.set.call(element, nextValue);
          else element.value = nextValue;
        } else if (element.isContentEditable) {
          element.textContent = target.clear ? target.text : String(element.textContent || "") + target.text;
        } else {
          return JSON.stringify({ ok: false, error: "not_editable", message: "Element is not editable." });
        }
        element.dispatchEvent(new InputEvent("input", { bubbles: true, inputType: "insertText", data: target.text }));
        element.dispatchEvent(new Event("change", { bubbles: true }));
        if (target.submit) {
          const form = element.form || element.closest("form");
          if (form && typeof form.requestSubmit === "function") form.requestSubmit();
          else if (form) form.submit();
          else {
            element.dispatchEvent(new KeyboardEvent("keydown", { bubbles: true, key: "Enter" }));
            element.dispatchEvent(new KeyboardEvent("keyup", { bubbles: true, key: "Enter" }));
          }
        }
        return JSON.stringify({ ok: true, selector: target.selector, element: target.handle || ensureHandle(element) });
      };
      const matchText = (value, query, mode) => {
        const haystack = String(value || "").trim();
        const needle = String(query || "").trim();
        if (mode === "regex") {
          try { return new RegExp(needle, "i").test(haystack); } catch (_) { return false; }
        }
        const h = haystack.toLowerCase();
        const n = needle.toLowerCase();
        if (mode === "contains") return h.includes(n);
        if (mode === "prefix") return h.startsWith(n);
        return h === n;
      };
      const findText = ({ tab, text, match, maxItems, linksOnly }) => {
        const selector = linksOnly ? "a[href]" : [interactiveSelector, headingSelector, "label", "[data-testid]", "article", "li"].join(",");
        const elements = uniqueVisible(Array.from(document.querySelectorAll(selector)))
          .filter((el) => matchText(labelFor(el) || textOf(el), text, match) || matchText(textOf(el), text, match))
          .slice(0, maxItems);
        return JSON.stringify({
          ok: elements.length > 0,
          tab,
          query: text,
          match,
          items: elements.map((el) => elementJSON(el, 160)),
          warnings: elements.length >= maxItems ? ["match limit reached; refine text or increase --max-items"] : [],
          nextActions: elements.map((el) => (roleFor(el) === "link" ? "open-link --element " : "click --element ") + ensureHandle(el))
        });
      };
      const waitCheck = (condition) => {
        if (condition.selector) return JSON.stringify({ ok: document.querySelector(condition.selector) !== null });
        if (condition.handle) return JSON.stringify({ ok: resolveHandle(condition.handle) !== null });
        if (condition.urlContains) return JSON.stringify({ ok: location.href.includes(condition.urlContains) });
        if (condition.titleContains) return JSON.stringify({ ok: document.title.includes(condition.titleContains) });
        if (condition.text) return JSON.stringify({ ok: textOf(document.body).toLowerCase().includes(String(condition.text).toLowerCase()) });
        if (condition.loaded) return JSON.stringify({ ok: document.readyState === "complete" || document.readyState === "interactive" });
        if (condition.resultsChanged) {
          const previous = state.snapshots[condition.resultsChanged];
          return JSON.stringify({ ok: Boolean(previous && previous.signature !== signature()) });
        }
        if (condition.networkIdle !== undefined) {
          const entries = performance.getEntriesByType("resource");
          const last = entries.reduce((max, entry) => Math.max(max, entry.responseEnd || entry.startTime || 0), 0);
          const idleMs = Number(condition.networkIdle) * 1000;
          return JSON.stringify({ ok: performance.now() - last >= idleMs });
        }
        return JSON.stringify({ ok: false });
      };
      return { snapshot, extract, findText, elementText, elementHTML, click, typeText, waitCheck };
    })();
    """#
}
