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

    public static func customizationsScan(mode: String, maxText: Int, step: Int) -> String {
        #"""
        (() => {
          \#(agentRuntime)
          return SafariCLI.customizationsScan({
            mode: \#(literal(mode)),
            maxText: \#(max(maxText, 1)),
            step: \#(max(step, 0))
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

    public static func click(selector: String?, element: String?, confirmDestructive: Bool) -> String {
        #"""
        (() => {
          \#(agentRuntime)
          return SafariCLI.click({
            selector: \#(optionalLiteral(selector)),
            handle: \#(optionalLiteral(element)),
            confirmDestructive: \#(confirmDestructive ? "true" : "false")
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
        case .domChanged(let signature):
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ domChanged: \#(literal(signature)) });
            })()
            """#
        case .modalOpen:
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ modalOpen: true });
            })()
            """#
        case .modalClosed:
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ modalClosed: true });
            })()
            """#
        case .cartCountChanged(let count):
            return #"""
            (() => {
              \#(agentRuntime)
              return SafariCLI.waitCheck({ cartCountChanged: \#(literal(count)) });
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
      const DEFAULT_RESPONSE_BUDGET_CHARS = 24000;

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
        const labelledBy = el.getAttribute("aria-labelledby");
        if (labelledBy) {
          const text = labelledBy.split(/\s+/)
            .map((id) => document.getElementById(id))
            .filter(Boolean)
            .map(textOf)
            .join(" ");
          if (text) return compact(text);
        }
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
        const parentText = el.parentElement ? textOf(el.parentElement) : "";
        if (["input", "button"].includes(el.tagName.toLowerCase()) && parentText && parentText.length < 240) return compact(parentText);
        return compact(textOf(el));
      };
      const roleFor = (el) => {
        const explicit = el.getAttribute("role");
        if (explicit) return explicit;
        const tag = el.tagName.toLowerCase();
        if (tag === "a") return "link";
        if (tag === "button") return "button";
        if (tag === "input") {
          const inputType = String(el.getAttribute("type") || "text").toLowerCase();
          if (inputType === "radio") return "radio";
          if (inputType === "checkbox") return "checkbox";
          if (["submit", "button", "reset"].includes(inputType)) return "button";
          return "input";
        }
        if (["textarea", "select"].includes(tag) || el.isContentEditable) return "input";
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
      const elementJSON = (el, maxText = 120, options = {}) => {
        const handle = ensureHandle(el);
        const tag = el.tagName.toLowerCase();
        const inputType = tag === "input" ? String(el.getAttribute("type") || "text").toLowerCase() : null;
        const role = roleFor(el);
        const choice = ["radio", "checkbox", "switch"].includes(role) || ["radio", "checkbox"].includes(inputType);
        const editable = !choice && (["input", "textarea", "select"].includes(tag) || el.isContentEditable || ["input", "textbox", "combobox", "searchbox"].includes(role));
        const safeValue = inputType === "password" ? null : (editable && "value" in el ? compact(el.value, maxText) : null);
        const href = tag === "a" ? el.href : null;
        const text = compact(role === "input" ? labelFor(el) : textOf(el), maxText);
        const nextActions = [];
        if (role === "link") nextActions.push("open-link --element " + handle);
        if (role === "button" || role === "link") nextActions.push("click --element " + handle);
        if (choice) nextActions.push("click --element " + handle + (el.checked ? " (currently selected)" : ""));
        if (editable) nextActions.push("type --element " + handle + " --text <text>");
        nextActions.push("text --element " + handle);
        const item = {
          handle,
          role,
          tag,
          text,
          name: compact(labelFor(el), maxText) || null,
          href,
          value: safeValue,
          placeholder: el.getAttribute("placeholder"),
          inputType,
          checked: choice && "checked" in el ? Boolean(el.checked) : null,
          disabled: Boolean(el.disabled || el.getAttribute("aria-disabled") === "true"),
          actionRole: actionRoleFor(el),
          dangerous: dangerousAction(actionRoleFor(el)),
          nextActions
        };
        if (options.includeDebug) {
          item.rect = rectFor(el);
          item.selector = selectorFor(el);
        }
        return item;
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
      const actionRoleFor = (el) => {
        const text = [labelFor(el), textOf(el), el?.getAttribute?.("aria-label") || ""].join(" ").toLowerCase();
        if (/\b(remove|delete|trash|clear|discard|cancel order)\b/.test(text)) return "remove_action";
        if (/\b(checkout|place order|pay|payment|purchase|submit order)\b/.test(text)) return "checkout_action";
        if (/\b(continue)\b/.test(text) && /\b(cart|checkout|order|payment)\b/.test(textOf(document.body).toLowerCase())) return "checkout_action";
        if (/\b(edit|modify|change)\b/.test(text)) return "edit_action";
        if (/\b(add|increase|\+)\b/.test(text) && /\b(cart|quantity|item)\b/.test(text)) return "quantity_increment";
        if (/\b(decrease|minus|-)\b/.test(text) && /\b(quantity|item)\b/.test(text)) return "quantity_decrement";
        if (/\b(add to cart|add item to cart|add to bag|add item)\b/.test(text)) return "add_to_cart_action";
        return null;
      };
      const dangerousAction = (role) => ["remove_action", "checkout_action"].includes(role);
      const jsonLength = (value) => {
        try {
          return JSON.stringify(value).length;
        } catch (_) {
          return String(value).length;
        }
      };
      const budgetItems = (items, budgetChars, basePayload = {}) => {
        const normalizedBudget = Math.max(Number(budgetChars) || DEFAULT_RESPONSE_BUDGET_CHARS, 1000);
        const kept = [];
        let usedChars = jsonLength({ ...basePayload, items: [], warnings: [], nextActions: [] });
        for (const item of items) {
          const itemChars = jsonLength(item) + 1;
          if (kept.length > 0 && usedChars + itemChars > normalizedBudget) break;
          kept.push(item);
          usedChars += itemChars;
        }
        return {
          items: kept,
          omittedCount: Math.max(0, items.length - kept.length),
          responseBudgetChars: normalizedBudget
        };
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
        case "links": return scopedQueryAll("a[href]");
        case "forms": return scopedQueryAll("form,input,textarea,select,[contenteditable=true]");
        case "headings": return scopedQueryAll(headingSelector);
        case "interactive": return scopedQueryAll(interactiveSelector);
        case "cards": return scopedQueryAll(cardSelector).filter((el) => textOf(el).length > 20);
        case "prices": return scopedQueryAll("body *").filter((el) => /\$[\d,]+/.test(textOf(el)) && textOf(el).length < 300);
        default:
          return scopedQueryAll([interactiveSelector, headingSelector, cardSelector].join(","));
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
      const topDialog = () => {
        const dialogs = uniqueVisible(Array.from(document.querySelectorAll("[role=dialog],[aria-modal=true],dialog")))
          .filter((el) => textOf(el).length > 0);
        return dialogs.length ? dialogs[dialogs.length - 1] : null;
      };
      const scopedQueryAll = (selector, preferDialog = true) => {
        const root = preferDialog ? topDialog() : null;
        return Array.from((root || document).querySelectorAll(selector));
      };
      const cartishText = (value) => /\b(cart|bag|basket|order summary|order cart|checkout)\b/i.test(String(value || ""));
      const blockingDialog = () => {
        const dialogs = uniqueVisible(Array.from(document.querySelectorAll("[role=dialog],[aria-modal=true],dialog")))
          .filter((el) => textOf(el).length > 0)
          .filter((el) => !cartishText([labelFor(el), compact(textOf(el), 200)].join(" ")));
        return dialogs.length ? dialogs[dialogs.length - 1] : null;
      };
      const cartCountText = () => {
        const controls = uniqueVisible(Array.from(document.querySelectorAll("button,a,[role=button],[aria-label]")));
        const candidate = controls.find((el) => {
          const text = [labelFor(el), textOf(el), el.getAttribute("aria-label") || ""].join(" ");
          return cartishText(text) && /\d+/.test(text);
        });
        if (!candidate) return null;
        const raw = [labelFor(candidate), textOf(candidate), candidate.getAttribute("aria-label") || ""].join(" ");
        // Normalize to a single "N item(s)" count instead of concatenated badge noise.
        const match = raw.match(/(\d+)\s*items?/i);
        if (match) return match[1] + (Number(match[1]) === 1 ? " item" : " items");
        const num = raw.match(/\d+/);
        return num ? (num[0] + " items") : compact(raw, 80);
      };
      const cartRoot = () => {
        const roots = uniqueVisible(Array.from(document.querySelectorAll("[role=dialog],aside,section,[data-testid*=\"cart\" i],[data-testid*=\"bag\" i],[class*=\"cart\" i],[class*=\"bag\" i]")))
          .filter((el) => cartishText([labelFor(el), textOf(el)].join(" ")));
        return roots.length ? roots[roots.length - 1] : null;
      };
      const pageObservation = () => {
        const dialog = topDialog();
        const cart = cartRoot();
        return {
          title: document.title || "",
          url: location.href,
          readyState: document.readyState,
          textSignature: signature(),
          topDialogTitle: dialog ? compact(labelFor(dialog) || textOf(dialog.querySelector("h1,h2,h3,[role=heading]")), 160) : null,
          topDialogText: dialog ? compact(textOf(dialog), 500) : null,
          cartCountText: cartCountText(),
          cartSummary: cart ? compact(textOf(cart), 800) : null
        };
      };
      const snapshot = ({ tab, type, maxElements, maxText }) => {
        const candidates = uniqueVisible(candidatesForType(type));
        const elements = candidates.slice(0, maxElements);
        const snapshotID = "s" + Date.now().toString(36);
        const page = pageInfo();
        const allItems = elements.map((el) => elementJSON(el, maxText));
        const budgeted = budgetItems(allItems, DEFAULT_RESPONSE_BUDGET_CHARS, { ok: true, tab, snapshotID, page });
        const maxElementOmittedCount = Math.max(0, candidates.length - elements.length);
        const omittedCount = maxElementOmittedCount + budgeted.omittedCount;
        const warnings = [];
        if (maxElementOmittedCount > 0) warnings.push("element limit reached; narrow with --type or increase --max-elements");
        if (budgeted.omittedCount > 0) warnings.push("response budget reached; returned first " + budgeted.items.length + " summarized elements; narrow with --type or use find-text/text for specific content");
        state.snapshots[snapshotID] = { signature: signature(), createdAt: Date.now(), url: location.href };
        return JSON.stringify({
          ok: true,
          tab,
          snapshotID,
          page,
          totalCandidateCount: candidates.length,
          omittedCount,
          responseBudgetChars: budgeted.responseBudgetChars,
          items: budgeted.items,
          warnings,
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
      const groupFor = (el, maxText) => {
        const fieldset = el.closest("fieldset");
        if (fieldset) {
          const legend = fieldset.querySelector("legend");
          if (legend && textOf(legend)) return compact(textOf(legend), maxText);
        }
        const container = el.closest("section,[role=group],[data-testid*=\"option\" i],[data-testid*=\"modifier\" i],[class*=\"option\" i],[class*=\"modifier\" i]") || el.parentElement;
        let current = container;
        while (current && current !== document.body) {
          const heading = current.querySelector("h1,h2,h3,h4,h5,h6,[role=heading]");
          if (heading && textOf(heading)) return compact(textOf(heading), maxText);
          current = current.parentElement;
        }
        return "";
      };
      const selectionLimitFor = (el) => {
        let current = el.parentElement;
        while (current && current !== document.body) {
          const text = textOf(current);
          const match = text.match(/(?:Required|Optional)?\s*•?\s*Select(?: up to)?\s+\d+/i);
          if (match) return match[0].trim();
          current = current.parentElement;
        }
        return null;
      };
      const controlJSON = (el, maxText) => {
        const handle = ensureHandle(el);
        const tag = el.tagName.toLowerCase();
        const role = roleFor(el);
        const inputType = tag === "input" ? String(el.getAttribute("type") || "text").toLowerCase() : role;
        const label = compact(labelFor(el), maxText);
        const group = groupFor(el, maxText);
        const checked = "checked" in el ? Boolean(el.checked) : null;
        const state = checked === true ? "selected" : (checked === false ? "not_selected" : null);
        const required = Boolean(el.required || el.getAttribute("aria-required") === "true");
        const value = inputType === "password" ? null : ("value" in el ? compact(el.value, maxText) : null);
        const actionRole = actionRoleFor(el);
        const selectable = ["radio", "checkbox", "switch", "button"].includes(role) || ["radio", "checkbox", "button", "submit"].includes(inputType);
        const editable = ["input", "textarea", "select", "textbox", "combobox", "searchbox"].includes(role) && !["radio", "checkbox"].includes(inputType);
        const actions = [];
        if (selectable) actions.push("click --element " + handle + (checked === true ? " (currently selected; click may deselect if optional)" : ""));
        if (editable) actions.push("type --element " + handle + " --text <text>");
        actions.push("text --element " + handle);
        return {
          handle,
          kind: "control",
          title: label || group || role,
          text: compact([group, label].filter(Boolean).join(" > ") || textOf(el), maxText * 2),
          href: null,
          price: priceFrom(label || textOf(el)),
          rating: null,
          fields: null,
          rows: null,
          group: group || null,
          inputType,
          value,
          checked,
          state,
          required,
          selectionLimit: selectionLimitFor(el),
          actionRole,
          dangerous: dangerousAction(actionRole),
          nextActions: actions
        };
      };
      const optionJSON = (el, maxText) => {
        const inputType = el.tagName.toLowerCase() === "input" ? String(el.getAttribute("type") || "text").toLowerCase() : roleFor(el);
        const label = compact(labelFor(el), maxText);
        const actionRole = actionRoleFor(el);
        return {
          handle: ensureHandle(el),
          label,
          inputType,
          checked: "checked" in el ? Boolean(el.checked) : null,
          value: "value" in el ? compact(el.value, maxText) : null,
          price: priceFrom(label),
          disabled: Boolean(el.disabled || el.getAttribute("aria-disabled") === "true"),
          actionRole,
          dangerous: dangerousAction(actionRole)
        };
      };
      const extractChoiceGroups = (maxItems, maxText) => {
        const controls = extractControls(500, maxText, true)
          .filter((item) => ["radio", "checkbox", "switch"].includes(item.inputType));
        const groups = new Map();
        for (const item of controls) {
          const group = item.group || "Ungrouped";
          const limit = item.selectionLimit || "";
          const optional = /optional/i.test(limit) || (!/required/i.test(limit) && !item.required);
          if (!groups.has(group)) {
            groups.set(group, {
              handle: null,
              kind: "choice_group",
              title: group,
              text: group,
              href: null,
              price: null,
              rating: null,
              fields: null,
              rows: null,
              options: [],
              selected: [],
              optional,
              group,
              inputType: null,
              value: null,
              checked: null,
              required: item.required,
              selectionLimit: item.selectionLimit,
              actionRole: null,
              dangerous: false,
              nextActions: []
            });
          }
          const current = groups.get(group);
          const label = item.title || item.text;
          current.options.push({
            handle: item.handle,
            label,
            inputType: item.inputType,
            checked: item.checked,
            state: item.checked === true ? "selected" : (item.checked === false ? "not_selected" : null),
            value: item.value,
            price: item.price,
            disabled: false,
            actionRole: item.actionRole,
            dangerous: item.dangerous
          });
          if (item.checked === true) {
            current.selected.push(label);
            current.rows = [...(current.rows || []), { selected: label }];
          }
          if (item.handle) current.nextActions.push("click --element " + item.handle + (item.checked ? " (currently selected)" : ""));
        }
        for (const group of groups.values()) {
          group.optionCount = group.options.length;
          group.selectionState = group.selected.length
            ? ("selected: " + group.selected.join(", "))
            : (group.optional ? "none selected (optional add-on; unselected options are not included)" : "none selected (required)");
        }
        return Array.from(groups.values()).slice(0, maxItems);
      };
      const budgetChoiceGroups = (groups, budgetChars, basePayload = {}) => {
        const normalizedBudget = Math.max(Number(budgetChars) || DEFAULT_RESPONSE_BUDGET_CHARS, 4000);
        // Always keep every group; trim per-group unselected options under budget pressure.
        const compactGroup = (group, maxUnselected) => {
          const selected = group.options.filter((o) => o.checked === true);
          const unselected = group.options.filter((o) => o.checked !== true);
          const keptUnselected = maxUnselected < 0 ? unselected : unselected.slice(0, maxUnselected);
          const omitted = unselected.length - keptUnselected.length;
          const copy = { ...group, options: [...selected, ...keptUnselected] };
          copy.omittedOptionCount = Math.max(0, omitted);
          return copy;
        };
        const measure = (list) => jsonLength({ ...basePayload, items: list, warnings: [], nextActions: [] });
        // Start with full groups; if over budget, progressively reduce unselected options.
        for (const cap of [-1, 12, 6, 3, 1, 0]) {
          const candidate = groups.map((group) => compactGroup(group, cap));
          if (measure(candidate) <= normalizedBudget || cap === 0) {
            return { items: candidate, responseBudgetChars: normalizedBudget };
          }
        }
        return { items: groups, responseBudgetChars: normalizedBudget };
      };
      const extractControls = (maxItems, maxText, customizationsOnly = false) => {
        const selector = [
          "input",
          "textarea",
          "select",
          "button",
          "[role=button]",
          "[role=radio]",
          "[role=checkbox]",
          "[role=switch]",
          "[contenteditable=true]"
        ].join(",");
        const root = customizationsOnly ? (topDialog() || document) : document;
        return uniqueVisible(Array.from(root.querySelectorAll(selector)))
          .filter((el) => {
            if (!customizationsOnly) return true;
            const text = [labelFor(el), groupFor(el, maxText), textOf(el)].join(" ").toLowerCase();
            return /milk|ice|whip|size|espresso|shot|sauce|syrup|topping|powder|sweet|cream|foam|cup/.test(text);
          })
          .slice(0, maxItems)
          .map((el) => controlJSON(el, maxText));
      };
      const extractCart = (maxItems, maxText) => {
        const root = cartRoot() || topDialog() || document.body;
        const controls = uniqueVisible(Array.from(root.querySelectorAll("button,a,[role=button],input")))
          .map((el) => controlJSON(el, maxText))
          .filter((item) => item.actionRole || /cart|checkout|continue|remove|add|item|quantity/i.test([item.title, item.text].join(" ")));
        const lines = textOf(root).split(/\n+/).map((line) => line.trim()).filter(Boolean);
        const priceLines = lines.filter((line) => /\$[\d,]+(?:\.\d{2})?/.test(line)).slice(0, maxItems);
        const rows = [];
        const count = cartCountText();
        if (count) rows.push({ label: "cart_count", value: count });
        priceLines.forEach((line, index) => rows.push({ label: "line_" + (index + 1), value: compact(line, maxText) }));
        return [{
          handle: root === document.body ? null : ensureHandle(root),
          kind: "cart_summary",
          title: cartishText(labelFor(root)) ? compact(labelFor(root), maxText) : "Cart summary",
          text: compact(textOf(root), maxText * 6),
          href: null,
          price: priceFrom(textOf(root)),
          rating: null,
          fields: null,
          rows,
          options: controls.slice(0, maxItems).map((item) => ({
            handle: item.handle,
            label: item.title || item.text,
            inputType: item.inputType,
            checked: item.checked,
            value: item.value,
            price: item.price,
            disabled: false,
            actionRole: item.actionRole,
            dangerous: item.dangerous
          })),
          group: "cart",
          inputType: null,
          value: null,
          checked: null,
          required: false,
          selectionLimit: null,
          actionRole: null,
          dangerous: false,
          nextActions: controls.slice(0, maxItems).map((item) => {
            const suffix = item.dangerous ? " (dangerous; requires confirmation)" : "";
            return "click --element " + item.handle + suffix;
          }).filter(Boolean)
        }];
      };
      const extract = ({ tab, type, maxItems, maxText }) => {
        let items;
        if (type === "links") items = extractLinks(maxItems, maxText);
        else if (type === "forms") items = extractForms(maxItems, maxText);
        else if (type === "cards") items = extractCards(maxItems, maxText);
        else if (type === "controls") items = extractControls(maxItems, maxText, false);
        else if (type === "customizations") items = extractChoiceGroups(maxItems, maxText);
        else if (type === "cart") items = extractCart(maxItems, maxText);
        else if (type === "prices") items = extractPrices(maxItems, maxText);
        else if (type === "tables") items = extractTables(maxItems, maxText);
        else items = [];
        const page = pageInfo();
        if (type === "customizations") {
          const budgetedGroups = budgetChoiceGroups(items, DEFAULT_RESPONSE_BUDGET_CHARS, { ok: true, tab, type, page });
          const trimmedOptions = budgetedGroups.items.reduce((sum, group) => sum + (group.omittedOptionCount || 0), 0);
          const groupWarnings = [];
          if (items.length >= maxItems) groupWarnings.push("group limit reached; increase --max-items if needed");
          if (trimmedOptions > 0) groupWarnings.push("trimmed " + trimmedOptions + " unselected option(s) to fit budget; selected options and all groups are preserved");
          return JSON.stringify({
            ok: true,
            tab,
            type,
            page,
            omittedCount: 0,
            responseBudgetChars: budgetedGroups.responseBudgetChars,
            items: budgetedGroups.items,
            warnings: groupWarnings,
            nextActions: ["click --element <handle>", "extract --type cart", "snapshot --type interactive"]
          });
        }
        const budgeted = budgetItems(items, DEFAULT_RESPONSE_BUDGET_CHARS, { ok: true, tab, type, page });
        const warnings = [];
        if (items.length >= maxItems) warnings.push("item limit reached; increase --max-items if needed");
        if (budgeted.omittedCount > 0) warnings.push("response budget reached; returned first " + budgeted.items.length + " summarized items; narrow extraction or use text for specific content");
        return JSON.stringify({
          ok: true,
          tab,
          type,
          page,
          omittedCount: budgeted.omittedCount,
          responseBudgetChars: budgeted.responseBudgetChars,
          items: budgeted.items,
          warnings,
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
        const role = actionRoleFor(element);
        if (dangerousAction(role) && !target.confirmDestructive) {
          return JSON.stringify({
            ok: false,
            error: "destructive_action_requires_confirmation",
            message: "Action '" + role + "' requires --confirm-destructive.",
            actionRole: role,
            observation: pageObservation()
          });
        }
        element.scrollIntoView({ block: "center", inline: "center" });
        if (typeof element.focus === "function") element.focus();
        element.click();
        return JSON.stringify({ ok: true, selector: target.selector, element: target.handle || ensureHandle(element), actionRole: role, observation: pageObservation() });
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
        return JSON.stringify({ ok: true, selector: target.selector, element: target.handle || ensureHandle(element), observation: pageObservation() });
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
        const root = topDialog() || document;
        const needle = String(text || "").trim().toLowerCase();
        const score = (el) => {
          const label = labelFor(el);
          const body = textOf(el);
          const haystack = (label || body).trim().toLowerCase();
          const role = roleFor(el);
          let value = 0;
          if (haystack === needle) value += 1000;
          else if (haystack.startsWith(needle)) value += 700;
          else if (haystack.includes(needle)) value += 400;
          if (["button", "link", "input", "radio", "checkbox", "switch"].includes(role)) value += 200;
          if (label && label.toLowerCase().includes(needle)) value += 100;
          value -= Math.min(body.length, 1000) / 10;
          return value;
        };
        const matches = uniqueVisible(Array.from(root.querySelectorAll(selector)))
          .filter((el) => matchText(labelFor(el) || textOf(el), text, match) || matchText(textOf(el), text, match))
          .sort((a, b) => score(b) - score(a));
        const elements = [];
        for (const el of matches) {
          if (elements.some((kept) => kept !== el && kept.contains(el))) continue;
          elements.push(el);
          if (elements.length >= maxItems) break;
        }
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
      const scrollableEnough = (node) => {
        if (!node || node.nodeType !== 1) return false;
        const style = window.getComputedStyle(node);
        const oy = style.overflowY;
        return (oy === "auto" || oy === "scroll") && node.scrollHeight > node.clientHeight + 40;
      };
      const scrollRootFor = (el) => {
        const root = el || document.body;
        const descendants = Array.from(root.querySelectorAll("*")).filter(scrollableEnough);
        if (descendants.length) {
          return descendants.sort((a, b) => (b.scrollHeight - b.clientHeight) - (a.scrollHeight - a.clientHeight))[0];
        }
        let node = root;
        while (node && node !== document.body) {
          if (scrollableEnough(node)) return node;
          node = node.parentElement;
        }
        return document.scrollingElement || document.documentElement || document.body;
      };
      const customizationsScan = ({ mode, maxText, step }) => {
        const root = scrollRootFor(topDialog() || document.scrollingElement || document.body);
        const metrics = () => ({
          scrollTop: Math.round(root.scrollTop || 0),
          scrollHeight: Math.round(root.scrollHeight || 0),
          clientHeight: Math.round(root.clientHeight || 0),
          atBottom: (root.scrollTop || 0) + (root.clientHeight || 0) >= (root.scrollHeight || 0) - 4
        });
        if (mode === "reset") {
          window.__safariCliScan = { groups: {}, order: [] };
          try { root.scrollTop = 0; } catch (_) {}
          return JSON.stringify({ ok: true, ...metrics() });
        }
        const store = window.__safariCliScan || (window.__safariCliScan = { groups: {}, order: [] });
        if (mode === "read") {
          const groups = extractChoiceGroups(500, maxText);
          for (const g of groups) {
            const key = g.group || "Ungrouped";
            if (!store.groups[key]) { store.groups[key] = { meta: g, opts: {}, order: [] }; store.order.push(key); }
            const sg = store.groups[key];
            sg.meta = { required: g.required, optional: g.optional, selectionLimit: g.selectionLimit };
            for (const o of g.options) {
              const ok = o.label || ("__" + (o.handle || ""));
              const existing = sg.opts[ok];
              if (!existing) sg.order.push(ok);
              if (!existing || o.checked === true || (o.handle && !existing.handle)) sg.opts[ok] = o;
            }
          }
          const before = metrics();
          try { root.scrollTop = Math.min((root.scrollTop || 0) + (step || Math.round((root.clientHeight || 400) * 0.8)), root.scrollHeight || 0); } catch (_) {}
          return JSON.stringify({ ok: true, ...before });
        }
        if (mode === "finish") {
          try { root.scrollTop = 0; } catch (_) {}
          const store2 = window.__safariCliScan || { groups: {}, order: [] };
          const items = store2.order.map((name) => {
            const sg = store2.groups[name];
            const options = sg.order.map((k) => sg.opts[k]).filter(Boolean);
            const selected = options.filter((o) => o.checked === true).map((o) => o.label);
            const optional = sg.meta.optional;
            return {
              handle: null,
              kind: "choice_group",
              title: name,
              text: name,
              href: null,
              price: null,
              rating: null,
              fields: null,
              rows: selected.map((s) => ({ selected: s })),
              options,
              selected,
              optional,
              group: name,
              inputType: null,
              value: null,
              checked: null,
              required: sg.meta.required,
              selectionState: selected.length
                ? ("selected: " + selected.join(", "))
                : (optional ? "none selected (optional add-on; unselected options are not included)" : "none selected (required)"),
              optionCount: options.length,
              selectionLimit: sg.meta.selectionLimit,
              actionRole: null,
              dangerous: false,
              nextActions: options.filter((o) => o.handle).map((o) => "click --element " + o.handle + (o.checked ? " (currently selected)" : ""))
            };
          });
          return JSON.stringify({ ok: true, page: pageInfo(), items });
        }
        return JSON.stringify({ ok: false, error: "bad_mode" });
      };
      const waitCheck = (condition) => {
        if (condition.selector) return JSON.stringify({ ok: document.querySelector(condition.selector) !== null });
        if (condition.handle) return JSON.stringify({ ok: resolveHandle(condition.handle) !== null });
        if (condition.urlContains) return JSON.stringify({ ok: location.href.includes(condition.urlContains) });
        if (condition.titleContains) return JSON.stringify({ ok: document.title.includes(condition.titleContains) });
        if (condition.text) return JSON.stringify({ ok: textOf(document.body).toLowerCase().includes(String(condition.text).toLowerCase()) });
        if (condition.loaded) return JSON.stringify({ ok: document.readyState === "complete" || document.readyState === "interactive" });
        if (condition.domChanged) return JSON.stringify({ ok: signature() !== condition.domChanged });
        if (condition.modalOpen) return JSON.stringify({ ok: blockingDialog() !== null });
        if (condition.modalClosed) return JSON.stringify({ ok: blockingDialog() === null });
        if (condition.cartCountChanged) return JSON.stringify({ ok: String(cartCountText() || "") !== String(condition.cartCountChanged || "") });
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
      return { snapshot, extract, findText, elementText, elementHTML, click, typeText, waitCheck, customizationsScan };
    })();
    """#
}
