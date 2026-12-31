#import "PLHeap.h"
#import "PLRootList.h"
#import "PLSwiftMeta.h"
#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import <ptrauth.h>
#import <substrate.h>

typedef struct {
    const void *state, *optionalSnapshot, *snapshot, *section, *item;
    const void *sectionID, *itemID, *viewType, *label, *iconType;
    const void *header, *footer, *secondary;
    const void *selectionState, *optionalItemID;
    int32_t cachedSnapshot, sections, sectionLookup, itemLookup;
    int32_t sectionIdentity, items, headerText, footerText;
    int32_t itemIdentity, itemType, labelText, secondaryText, badgeNumber;
    int32_t icon, iconTypeOffset;
    int32_t selectionStateOffset, currentSelectionOffset;
    uint32_t some, sectionTag, itemTag, labelTag, noIcon, utIcon;
    uint32_t optionalItemSome;
} PLSettings27Layout;

static PLSettings27Layout layout;
static id sidebarState;
static id selectionState;
static UIViewController *savedDetailHost;
static BOOL savedDetailNavBarHidden;
static BOOL collapsePending;
static NSDictionary *coldURLEntry;
static CFTimeInterval coldURLGraceUntil;
static BOOL pendingColdLaunch;
static BOOL updating;
static BOOL fillingDetail;
static BOOL hookedMutations;

static const void *PLSettings27Type(NSString *module, NSString *name, char kind) {
    NSString *mangled = [NSString stringWithFormat:@"%lu%@%lu%@%c", (unsigned long)module.length,
                                                   module, (unsigned long)name.length, name, kind];
    return PLSwiftTypeByMangledName(mangled.UTF8String);
}

static BOOL PLSettings27SameType(const void *metadata, const char *name) {
    return metadata && metadata == PLSwiftTypeByMangledName(name);
}

static BOOL PLSettings27SameNominalType(const void *metadata, const char *example) {
    const void *other = PLSwiftTypeByMangledName(example);
    if (!metadata || !other || *(const uintptr_t *)metadata != *(const uintptr_t *)other) return NO;
    return ptrauth_strip(((const void *const *)metadata)[1],
                         ptrauth_key_process_independent_data) ==
           ptrauth_strip(((const void *const *)other)[1], ptrauth_key_process_independent_data);
}

static const void *PLSettings27ElementType(const void *metadata, const char *example) {
    return PLSettings27SameNominalType(metadata, example) ? ((const void *const *)metadata)[2]
                                                          : NULL;
}

static BOOL PLSettings27DictionaryMatches(const void *dictionary, const void *key,
                                          const void *value) {
    return PLSettings27SameNominalType(dictionary, "SDyS2iG") &&
           ((const void *const *)dictionary)[2] == key &&
           ((const void *const *)dictionary)[3] == value;
}

static const void *PLSettings27CasePayload(const void *metadata, const char *name) {
    const void *payload = PLSwiftTypeOfField(metadata, name);
    if (payload && *(const uintptr_t *)payload == 0x301) {
        const uintptr_t *tuple = payload;
        return tuple[1] == 1 && tuple[4] == 0 ? (const void *)tuple[3] : NULL;
    }
    return payload;
}

static BOOL PLSettings27ResolveLayout(void) {
    layout.state = PLSettings27Type(@"SettingsApp", @"SettingsSidebarListState", 'C');
    if (!layout.state) return NO;
    layout.cachedSnapshot = PLSwiftClassOffsetOfField(layout.state, "_cachedSnapshot");
    layout.optionalSnapshot = PLSwiftTypeOfField(layout.state, "_cachedSnapshot");
    if (layout.cachedSnapshot < 0 || !layout.optionalSnapshot) return NO;
    layout.some = PLSwiftEnumTagNamed(layout.optionalSnapshot, "some");
    if (layout.some == UINT32_MAX) return NO;
    layout.snapshot = PLSettings27ElementType(layout.optionalSnapshot, "SiSg");
    if (!layout.snapshot) return NO;
    layout.sections = PLSwiftStructOffsetOfField(layout.snapshot, "sections");
    layout.sectionLookup = PLSwiftStructOffsetOfField(layout.snapshot, "sectionIdentifierLookup");
    layout.itemLookup = PLSwiftStructOffsetOfField(layout.snapshot, "itemIdentifierLookup");
    layout.section =
        PLSettings27ElementType(PLSwiftTypeOfField(layout.snapshot, "sections"), "SaySiG");
    if (!layout.section) return NO;
    layout.sectionID = PLSwiftTypeOfField(layout.section, "id");
    layout.sectionIdentity = PLSwiftStructOffsetOfField(layout.section, "id");
    layout.items = PLSwiftStructOffsetOfField(layout.section, "items");
    layout.headerText = PLSwiftStructOffsetOfField(layout.section, "headerText");
    layout.footerText = PLSwiftStructOffsetOfField(layout.section, "footerText");
    layout.header = PLSwiftTypeOfField(layout.section, "headerText");
    layout.footer = PLSwiftTypeOfField(layout.section, "footerText");
    layout.item = PLSettings27ElementType(PLSwiftTypeOfField(layout.section, "items"), "SaySiG");
    if (!layout.item || !layout.sectionID || !layout.header || !layout.footer) return NO;
    layout.itemID = PLSwiftTypeOfField(layout.item, "id");
    layout.viewType = PLSwiftTypeOfField(layout.item, "type");
    layout.itemIdentity = PLSwiftStructOffsetOfField(layout.item, "id");
    layout.itemType = PLSwiftStructOffsetOfField(layout.item, "type");
    layout.label = PLSettings27Type(@"SettingsHost", @"SettingsListLabelModel", 'V');
    if (!layout.itemID || !layout.viewType || !layout.label) return NO;
    layout.labelText = PLSwiftStructOffsetOfField(layout.label, "text");
    layout.secondaryText = PLSwiftStructOffsetOfField(layout.label, "secondaryText");
    layout.secondary = PLSwiftTypeOfField(layout.label, "secondaryText");
    layout.badgeNumber = PLSwiftStructOffsetOfField(layout.label, "badgeNumber");
    layout.icon = PLSwiftStructOffsetOfField(layout.label, "icon");
    const void *icon = PLSwiftTypeOfField(layout.label, "icon");
    layout.iconType = PLSwiftTypeOfField(icon, "iconType");
    layout.iconTypeOffset = PLSwiftStructOffsetOfField(icon, "iconType");
    if (!layout.secondary || !layout.iconType) return NO;
    layout.sectionTag = PLSwiftEnumTagNamed(layout.sectionID, "extensionSection");
    layout.itemTag = PLSwiftEnumTagNamed(layout.itemID, "connectedHeadphone");
    layout.labelTag = PLSwiftEnumTagNamed(layout.viewType, "label");
    layout.noIcon = PLSwiftEnumTagNamed(layout.iconType, "none");
    layout.utIcon = PLSwiftEnumTagNamed(layout.iconType, "utType");
    layout.selectionState = PLSwiftTypeOfField(layout.state, "_selectionState");
    layout.selectionStateOffset = PLSwiftClassOffsetOfField(layout.state, "_selectionState");
    layout.currentSelectionOffset = -1;
    layout.optionalItemID = PLSwiftOptionalMetadata(layout.itemID);
    layout.optionalItemSome =
        layout.optionalItemID ? PLSwiftEnumTagNamed(layout.optionalItemID, "some") : UINT32_MAX;
    if (PLSwiftTypeIsClass(layout.selectionState) && layout.optionalItemID) {
        const void *genericArgs[1] = {layout.itemID};
        const void *storageType = PLSwiftTypeOfClassField(
            layout.selectionState, "currentSelectionStorage", genericArgs, 1);
        Ivar selectionIvar =
            class_getInstanceVariable((Class)layout.selectionState, "currentSelectionStorage");
        size_t optionalSize = PLSwiftTypeSize(layout.optionalItemID);
        size_t instanceSize = class_getInstanceSize((Class)layout.selectionState);
        if (selectionIvar && storageType == layout.optionalItemID && optionalSize > 0 &&
            optionalSize <= 256) {
            ptrdiff_t offset = ivar_getOffset(selectionIvar);
            if (offset >= 16 && (size_t)offset + optionalSize <= instanceSize) {
                layout.currentSelectionOffset = (int32_t)offset;
            }
        }
    } else {
        layout.selectionState = NULL;
    }
    const int32_t offsets[] = {
        layout.sections, layout.sectionLookup, layout.itemLookup,    layout.sectionIdentity,
        layout.items,    layout.headerText,    layout.footerText,    layout.itemIdentity,
        layout.itemType, layout.labelText,     layout.secondaryText, layout.badgeNumber,
        layout.icon,     layout.iconTypeOffset};
    for (NSUInteger i = 0; i < sizeof(offsets) / sizeof(offsets[0]); i++)
        if (offsets[i] < 0) return NO;
    return PLSettings27DictionaryMatches(
               PLSwiftTypeOfField(layout.snapshot, "sectionIdentifierLookup"), layout.sectionID,
               layout.section) &&
           PLSettings27DictionaryMatches(
               PLSwiftTypeOfField(layout.snapshot, "itemIdentifierLookup"), layout.itemID,
               layout.item) &&
           PLSettings27SameType(PLSettings27CasePayload(layout.sectionID, "extensionSection"),
                                "Si") &&
           PLSettings27SameType(PLSettings27CasePayload(layout.itemID, "connectedHeadphone"),
                                "SS") &&
           PLSettings27CasePayload(layout.viewType, "label") == layout.label &&
           PLSettings27SameType(PLSwiftTypeOfField(layout.label, "text"), "SS") &&
           PLSettings27SameType(layout.secondary, "SSSg") &&
           PLSettings27SameType(PLSwiftTypeOfField(layout.label, "badgeNumber"), "Si") &&
           !PLSwiftEnumCaseHasPayload(layout.iconType, layout.noIcon) &&
           PLSwiftTypeStride(layout.optionalSnapshot) <= 4096 && layout.sectionTag != UINT32_MAX &&
           layout.itemTag != UINT32_MAX && layout.labelTag != UINT32_MAX &&
           layout.noIcon != UINT32_MAX &&
           PLSwiftEnumTagNamed(layout.header, "none") != UINT32_MAX &&
           PLSwiftEnumTagNamed(layout.footer, "none") != UINT32_MAX &&
           PLSwiftEnumTagNamed(layout.secondary, "none") != UINT32_MAX;
}

static void PLSettings27ClearOptional(void *value, const void *metadata) {
    PLSwiftValueDestroy(value, metadata);
    memset(value, 0, PLSwiftTypeSize(metadata));
    PLSwiftEnumInject(value, PLSwiftEnumTagNamed(metadata, "none"), metadata);
}

static void PLSettings27DestroySnapshotCopy(void *copy) {
    PLSwiftEnumInject(copy, layout.some, layout.optionalSnapshot);
    PLSwiftValueDestroy(copy, layout.optionalSnapshot);
    free(copy);
}

static void PLSettings27Update(void) {
    if (!sidebarState) {
        __unsafe_unretained id instances[1];
        if (!PLHeapFindInstances((Class)layout.state, instances, 1)) return;
        // keep the state alive while the observer retains its address
        sidebarState = [instances[0] retain];
    }
    uint8_t *snapshot = (uint8_t *)(void *)sidebarState + layout.cachedSnapshot;
    if (PLSwiftEnumTag(snapshot, layout.optionalSnapshot) != layout.some) return;
    uint8_t *copy = calloc(1, PLSwiftTypeStride(layout.optionalSnapshot));
    if (!copy) return;
    PLSwiftValueInitializeWithCopy(copy, snapshot, layout.optionalSnapshot);
    PLSwiftEnumProject(copy, layout.optionalSnapshot);
    const void *array = copy + layout.sections;
    NSInteger count = PLSwiftArrayCount(array);
    if (count <= 0) {
        PLSettings27DestroySnapshotCopy(copy);
        return;
    }

    const NSInteger sectionIndex = NSIntegerMin;
    const void *templateSection = NULL, *templateItem = NULL;
    for (NSInteger i = 0; i < count; i++) {
        const uint8_t *section = PLSwiftArrayElement(array, i, PLSwiftTypeStride(layout.section));
        const void *identity = section + layout.sectionIdentity;
        if (PLSwiftEnumTag(identity, layout.sectionID) == layout.sectionTag &&
            *(const NSInteger *)identity == sectionIndex) {
            PLSettings27DestroySnapshotCopy(copy);
            return;
        }
        const void *items = section + layout.items;
        for (NSInteger j = 0; j < PLSwiftArrayCount(items); j++) {
            const uint8_t *item = PLSwiftArrayElement(items, j, PLSwiftTypeStride(layout.item));
            if (PLSwiftEnumTag(item + layout.itemType, layout.viewType) == layout.labelTag) {
                templateSection = section;
                templateItem = item;
                break;
            }
        }
    }
    NSArray<NSDictionary *> *entries = PLRootListPreferenceEntries();
    if (!templateSection || !templateItem || !entries.count) {
        PLSettings27DestroySnapshotCopy(copy);
        return;
    }

    uint8_t *section = calloc(1, PLSwiftTypeStride(layout.section));
    uint8_t *item = calloc(1, PLSwiftTypeStride(layout.item));
    if (!section || !item) {
        PLSettings27DestroySnapshotCopy(copy);
        free(section);
        free(item);
        return;
    }

    PLSwiftValueInitializeWithCopy(section, templateSection, layout.section);
    void *sectionID = section + layout.sectionIdentity;
    PLSwiftValueDestroy(sectionID, layout.sectionID);
    memset(sectionID, 0, PLSwiftTypeSize(layout.sectionID));
    *(NSInteger *)sectionID = sectionIndex;
    PLSwiftEnumInject(sectionID, layout.sectionTag, layout.sectionID);
    PLSettings27ClearOptional(section + layout.headerText, layout.header);
    PLSettings27ClearOptional(section + layout.footerText, layout.footer);

    PLSwiftArrayRemoveAll(section + layout.items, layout.item);

    const BOOL utIcons = layout.utIcon != UINT32_MAX;
    BOOL success = YES;
    for (NSDictionary *entry in entries) {
        NSString *title = entry[@"label"];
        PLSwiftValueInitializeWithCopy(item, templateItem, layout.item);
        void *identity = item + layout.itemIdentity;
        PLSwiftValueDestroy(identity, layout.itemID);
        memset(identity, 0, PLSwiftTypeSize(layout.itemID));
        NSString *key = [@"preferenceloader:" stringByAppendingString:entry[@"identifier"]];
        PLSwiftStringInitialize(key.UTF8String, identity);
        PLSwiftEnumInject(identity, layout.itemTag, layout.itemID);
        void *viewType = item + layout.itemType;
        PLSwiftEnumProject(viewType, layout.viewType);
        PLSwiftStringAssign((uint8_t *)viewType + layout.labelText, title.UTF8String);
        PLSettings27ClearOptional((uint8_t *)viewType + layout.secondaryText, layout.secondary);
        *(NSInteger *)((uint8_t *)viewType + layout.badgeNumber) = 0;
        void *icon = (uint8_t *)viewType + layout.icon + layout.iconTypeOffset;
        PLSwiftValueDestroy(icon, layout.iconType);
        memset(icon, 0, PLSwiftTypeSize(layout.iconType));
        if (utIcons) {
            PLSwiftEnumProject(icon, layout.iconType);
            PLSwiftStringInitialize(
                [kPLIconPrefix stringByAppendingString:entry[@"identifier"]].UTF8String, icon);
            PLSwiftEnumInject(icon, layout.utIcon, layout.iconType);
        } else {
            PLSwiftEnumInject(icon, layout.noIcon, layout.iconType);
        }
        PLSwiftEnumInject(viewType, layout.labelTag, layout.viewType);
        PLSwiftArrayAppendValue(section + layout.items, item, layout.item);
        success = PLSwiftDictionarySetValue(copy + layout.itemLookup, identity, layout.itemID, item,
                                            layout.item);
        PLSwiftValueDestroy(item, layout.item);
        if (!success) break;
    }
    if (success)
        success = PLSwiftDictionarySetValue(copy + layout.sectionLookup, sectionID,
                                            layout.sectionID, section, layout.section);
    if (success) {
        PLSwiftArrayAppendValue(copy + layout.sections, section, layout.section);
        PLSwiftEnumInject(copy, layout.some, layout.optionalSnapshot);
        PLSwiftValueDestroy(snapshot, layout.optionalSnapshot);
        PLSwiftValueInitializeWithCopy(snapshot, copy, layout.optionalSnapshot);
        PLSwiftEnumProject(copy, layout.optionalSnapshot);
    }
    PLSwiftValueDestroy(section, layout.section);
    free(item);
    free(section);
    PLSettings27DestroySnapshotCopy(copy);
}

static void PLSettings27Inject(CFRunLoopObserverRef observer, CFRunLoopActivity activity,
                               void *info) {
    if (updating) return;
    updating = YES;
    @try {
        PLSettings27Update();
        PLSettings27FillDetailColumn();
    } @finally {
        updating = NO;
    }
}

// The list builds its snapshot lazily: when the cache is empty, its getter builds one, stores it
// through ObservationRegistrar.withMutation(of:keyPath:_:) and returns what the cache holds after
// that store. Adding the section right after the store therefore puts it into the snapshot the
// list renders, inside the mutation SwiftUI is told about. A change to the cache at any other
// moment stays invisible until something else makes the list read it again, which on 27.0.1 may
// never happen (the runloop observer below lost that race on a slow device).
//
// withMutation<Subject: Observable, Member, T>(of:keyPath:_:) is generic and rethrows: the subject
// by address, the key path, the closure as function and context, T's metadata and the subject's
// Observable witness table (Subject and Member come from the key path); the registrar in the self
// register (x20, which clang calls swift_context), the result's address in the indirect-result
// register and the error register.
#define PL_SWIFTCALL __attribute__((swiftcall))
typedef PL_SWIFTCALL void (*PLWithMutationFn)(
    __attribute__((swift_indirect_result)) void *result, const void *subject, const void *keyPath,
    const void *mutation, const void *context, const void *resultType, const void *witness,
    __attribute__((swift_context)) void *registrar, __attribute__((swift_error_result)) void **error);

static PLWithMutationFn PLOriginalWithMutation;
static BOOL layoutTried, layoutResolved;

static BOOL PLSettings27EnsureLayout(void) {
    if (!layoutTried) {
        layoutTried = YES;
        layoutResolved = PLSettings27ResolveLayout();
    }
    return layoutResolved;
}

static PL_SWIFTCALL void PLWithMutation(
    __attribute__((swift_indirect_result)) void *result, const void *subject, const void *keyPath,
    const void *mutation, const void *context, const void *resultType, const void *witness,
    __attribute__((swift_context)) void *registrar, __attribute__((swift_error_result)) void **error) {
    PLOriginalWithMutation(result, subject, keyPath, mutation, context, resultType, witness,
                           registrar, error);
    if (*error || updating || !NSThread.isMainThread || !PLSettings27EnsureLayout()) return;
    id object = *(__unsafe_unretained id const *)subject;
    if (!object) return;
    Class cls = object_getClass(object);
    if (layout.selectionState && cls == (Class)layout.selectionState) {
        if (selectionState != object) {
            [selectionState release];
            selectionState = [object retain];
        }
        PLSettings27FillDetailColumn();
        return;
    }
    if (cls != (Class)layout.state) return;
    if (sidebarState != object) {
        [sidebarState release];
        sidebarState = [object retain];
        [selectionState release];
        selectionState = nil;
    }
    updating = YES;
    @try {
        PLSettings27Update();
    } @finally {
        updating = NO;
    }
}

static BOOL PLSettings27HookMutations(void) {
    void *symbol = dlsym(RTLD_DEFAULT, "$s11Observation0A9RegistrarV12withMutation2of7keyPath_q0_x_"
                                       "s03KeyG0Cyxq_Gq0_yKXEtKAA10ObservableRzr1_lF");
    if (!symbol) return NO;
    MSHookFunction(symbol, (void *)PLWithMutation, (void **)&PLOriginalWithMutation);
    return PLOriginalWithMutation != NULL;
}

static UIWindow *PLSettings27KeyWindow(void) {
    UIWindow *key = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows)
            if (window.isKeyWindow) key = window;
    }
    return key;
}

static UISplitViewController *PLSettings27FindSplitViewController(UIViewController *controller,
                                                                  int depth) {
    if (!controller || depth > 30) return nil;
    if ([controller isKindOfClass:UISplitViewController.class])
        return (UISplitViewController *)controller;
    UISplitViewController *found =
        PLSettings27FindSplitViewController(controller.presentedViewController, depth + 1);
    if (found) return found;
    for (UIViewController *child in controller.childViewControllers) {
        found = PLSettings27FindSplitViewController(child, depth + 1);
        if (found) return found;
    }
    return nil;
}

static UISplitViewController *PLSettings27SplitViewController(void) {
    UIWindow *key = PLSettings27KeyWindow();
    return key ? PLSettings27FindSplitViewController(key.rootViewController, 0) : nil;
}

static UICollectionView *PLFindCollectionView(UIView *view) {
    if ([view isKindOfClass:UICollectionView.class]) return (UICollectionView *)view;
    for (UIView *subview in view.subviews) {
        UICollectionView *found = PLFindCollectionView(subview);
        if (found) return found;
    }
    return nil;
}

static id PLSettings27SelectionState(void) {
    if (!selectionState && sidebarState && layout.selectionState &&
        layout.selectionStateOffset >= 0) {
        id candidate = *(__unsafe_unretained id *)((uint8_t *)(void *)sidebarState +
                                                   layout.selectionStateOffset);
        if (candidate && object_getClass(candidate) == (Class)layout.selectionState) {
            selectionState = [candidate retain];
        }
    }
    return selectionState;
}

static NSDictionary *PLSettings27EntryForIdentifierKey(NSString *key) {
    static NSString *const prefix = @"preferenceloader:";
    if (![key hasPrefix:prefix]) return nil;
    NSString *identifier = [key substringFromIndex:prefix.length];
    for (NSDictionary *entry in PLRootListPreferenceEntries()) {
        if ([entry[@"identifier"] isEqual:identifier]) return entry;
    }
    return nil;
}

typedef NS_ENUM(NSInteger, PLSettings27SelectionKind) {
    PLSettings27SelectionUnknown = 0,
    PLSettings27SelectionNone,
    PLSettings27SelectionSystem,
    PLSettings27SelectionEntry,
};

static PLSettings27SelectionKind PLSettings27ReadSelectionFromState(NSDictionary **entryOut) {
    if (entryOut) *entryOut = nil;
    id state = PLSettings27SelectionState();
    if (!state || layout.currentSelectionOffset < 0 || !layout.optionalItemID ||
        layout.optionalItemSome == UINT32_MAX)
        return PLSettings27SelectionUnknown;
    size_t size = PLSwiftTypeSize(layout.optionalItemID);
    if (size == 0 || size > 256) return PLSettings27SelectionUnknown;

    const void *field = (const uint8_t *)(void *)state + layout.currentSelectionOffset;
    if (PLSwiftEnumTag(field, layout.optionalItemID) != layout.optionalItemSome)
        return PLSettings27SelectionNone;

    _Alignas(16) uint8_t copy[256];
    memset(copy, 0, size);
    PLSwiftValueInitializeWithCopy(copy, field, layout.optionalItemID);
    PLSwiftEnumProject(copy, layout.optionalItemID);

    char *raw = NULL;
    if (PLSwiftEnumTag(copy, layout.itemID) == layout.itemTag) {
        PLSwiftEnumProject(copy, layout.itemID);
        raw = PLSwiftStringCopyUTF8(copy);
        PLSwiftEnumInject(copy, layout.itemTag, layout.itemID);
    }
    PLSwiftEnumInject(copy, layout.optionalItemSome, layout.optionalItemID);
    PLSwiftValueDestroy(copy, layout.optionalItemID);

    if (!raw) return PLSettings27SelectionSystem;
    NSString *key = [NSString stringWithUTF8String:raw];
    free(raw);
    NSDictionary *entry = key ? PLSettings27EntryForIdentifierKey(key) : nil;
    if (!entry) return PLSettings27SelectionSystem;
    if (entryOut) *entryOut = entry;
    return PLSettings27SelectionEntry;
}

static void PLSettings27SetSelectionForEntry(NSDictionary *entry) {
    id state = PLSettings27SelectionState();
    if (state && entry && layout.currentSelectionOffset >= 0 && layout.optionalItemID &&
        layout.optionalItemSome != UINT32_MAX) {
        size_t size = PLSwiftTypeSize(layout.optionalItemID);
        if (size > 0 && size <= 256) {
            void *field = (uint8_t *)(void *)state + layout.currentSelectionOffset;
            NSString *key = [@"preferenceloader:" stringByAppendingString:entry[@"identifier"]];
            PLSwiftValueDestroy(field, layout.optionalItemID);
            memset(field, 0, size);
            PLSwiftStringInitialize(key.UTF8String, field);
            PLSwiftEnumInject(field, layout.itemTag, layout.itemID);
            PLSwiftEnumInject(field, layout.optionalItemSome, layout.optionalItemID);
        }
    }

    UISplitViewController *split = PLSettings27SplitViewController();
    UIViewController *primary =
        split ? [split viewControllerForColumn:UISplitViewControllerColumnPrimary] : nil;
    if (![primary isKindOfClass:UINavigationController.class]) return;
    UICollectionView *list = PLFindCollectionView(
        ((UINavigationController *)primary).viewControllers.firstObject.viewIfLoaded);
    if (!list) return;
    NSArray<NSDictionary *> *entries = PLRootListPreferenceEntries();
    NSUInteger itemIndex = [entries indexOfObject:entry];
    NSInteger last = list.numberOfSections - 1;
    if (itemIndex == NSNotFound || last < 0 ||
        [list numberOfItemsInSection:last] != (NSInteger)entries.count)
        return;
    NSIndexPath *path = [NSIndexPath indexPathForItem:(NSInteger)itemIndex inSection:last];
    [list selectItemAtIndexPath:path
                       animated:NO
                 scrollPosition:UICollectionViewScrollPositionNone];
}

static PLSettings27SelectionKind PLSettings27ReadSelectionInView(UIView *view,
                                                                 NSDictionary **entryOut) {
    if (entryOut) *entryOut = nil;
    UICollectionView *list = PLFindCollectionView(view);
    if (!list) return PLSettings27SelectionUnknown;
    NSArray<NSIndexPath *> *selected = list.indexPathsForSelectedItems;
    if (selected.count == 0) return PLSettings27SelectionNone;
    NSArray<NSDictionary *> *entries = PLRootListPreferenceEntries();
    NSInteger last = list.numberOfSections - 1;
    if (selected.count == 1 && selected.firstObject.section == last &&
        [list numberOfItemsInSection:last] == (NSInteger)entries.count) {
        if (entryOut) *entryOut = entries[selected.firstObject.item];
        return PLSettings27SelectionEntry;
    }
    return PLSettings27SelectionSystem;
}

static BOOL PLSettings27SelectionLayoutReady(void) {
    return layout.selectionState && layout.selectionStateOffset >= 0 &&
           layout.currentSelectionOffset >= 0 && layout.optionalItemID &&
           layout.optionalItemSome != UINT32_MAX;
}

static UINavigationController *PLSettings27DetailColumn(void) {
    UISplitViewController *split = PLSettings27SplitViewController();
    if (!split || split.isCollapsed) return nil;
    UIViewController *column = [split viewControllerForColumn:UISplitViewControllerColumnSecondary];
    return [column isKindOfClass:UINavigationController.class] ? (UINavigationController *)column
                                                               : nil;
}

static UINavigationController *PLSettings27SecondaryColumn(UISplitViewController *split) {
    if (!split) return nil;
    UIViewController *column = [split viewControllerForColumn:UISplitViewControllerColumnSecondary];
    return [column isKindOfClass:UINavigationController.class] ? (UINavigationController *)column
                                                               : nil;
}

static void PLSettings27NoteReplacedHost(UIViewController *host) {
    if (savedDetailHost || collapsePending || !host || PLRootListIsFilledContainer(host)) return;
    savedDetailHost = [host retain];
    savedDetailNavBarHidden = NO;
}

static void PLSettings27RestoreDetailHost(UINavigationController *detail) {
    UIViewController *root = detail.viewControllers.firstObject;
    if (!detail || !PLRootListIsFilledContainer(root)) {
        if (root && !PLRootListIsFilledContainer(root)) {
            [savedDetailHost release];
            savedDetailHost = nil;
            savedDetailNavBarHidden = NO;
        }
        return;
    }
    if (!savedDetailHost) return;
    UIViewController *host = [savedDetailHost retain];
    BOOL hidden = savedDetailNavBarHidden;
    fillingDetail = YES;
    @try {
        [detail setViewControllers:@[host] animated:NO];
        [detail setNavigationBarHidden:hidden animated:NO];
        [savedDetailHost release];
        savedDetailHost = nil;
        savedDetailNavBarHidden = NO;
    } @catch (NSException *exception) {
        PLRootListNote([NSString stringWithFormat:@"[iOS27] restore raised %@: %@",
                                                  exception.name, exception.reason]);
    } @finally {
        fillingDetail = NO;
        [host release];
    }
}

static void PLSettings27PlacePaneInDetailColumn(UINavigationController *detail,
                                                UIViewController *pane, BOOL popToRoot) {
    if (!detail || !pane) return;
    if (detail.viewControllers.firstObject == pane) {
        fillingDetail = YES;
        @try {
            if (popToRoot && detail.viewControllers.count > 1) {
                [detail popToRootViewControllerAnimated:NO];
            }
            if (detail.topViewController == pane && detail.isNavigationBarHidden) {
                [detail setNavigationBarHidden:NO animated:NO];
            }
        } @catch (NSException *exception) {
            PLRootListNote([NSString stringWithFormat:@"[iOS27] detail update raised %@: %@",
                                                      exception.name, exception.reason]);
        } @finally {
            fillingDetail = NO;
        }
        return;
    }

    UIViewController *root = detail.viewControllers.firstObject;
    if (root && !PLRootListIsFilledContainer(root)) {
        if (root != savedDetailHost) {
            [savedDetailHost release];
            savedDetailHost = [root retain];
        }
        savedDetailNavBarHidden = detail.isNavigationBarHidden;
    }

    fillingDetail = YES;
    @try {
        NSArray<UIViewController *> *moved = @[pane];
        // Detach the pane (and any subpages pushed on top of it) if a collapse/expand transition
        // left it in another navigation stack.
        UINavigationController *oldNav = pane.navigationController;
        if (oldNav && oldNav != detail) {
            NSArray<UIViewController *> *oldStack = oldNav.viewControllers;
            NSUInteger index = [oldStack indexOfObjectIdenticalTo:pane];
            if (index != NSNotFound) {
                if (!popToRoot) {
                    moved = [oldStack subarrayWithRange:NSMakeRange(index, oldStack.count - index)];
                }
                if (index > 0) {
                    [oldNav setViewControllers:[oldStack subarrayWithRange:NSMakeRange(0, index)]
                                      animated:NO];
                }
            }
        }

        for (UIViewController *controller in moved) {
            if ([controller respondsToSelector:@selector(setRootController:)])
                [controller performSelector:@selector(setRootController:) withObject:detail];
        }
        if (moved.count == 1) {
            [detail setNavigationBarHidden:NO animated:NO];
        }
        [detail setViewControllers:moved animated:NO];
    } @catch (NSException *exception) {
        PLRootListNote([NSString stringWithFormat:@"[iOS27] detail fill raised %@: %@",
                                                  exception.name, exception.reason]);
    } @finally {
        fillingDetail = NO;
    }
}

static void PLSettings27FinishCollapse(void) {
    if (fillingDetail || !collapsePending) return;
    UISplitViewController *split = PLSettings27SplitViewController();
    if (!split) return;
    if (!split.isCollapsed) {
        collapsePending = NO;
        return;
    }

    UINavigationController *target = PLSettings27Navigation();
    if (!target) return;

    UINavigationController *secondary = PLSettings27SecondaryColumn(split);
    NSArray<UIViewController *> *moved = nil;
    if (secondary && PLRootListIsFilledContainer(secondary.viewControllers.firstObject)) {
        moved = [[secondary.viewControllers copy] autorelease];
    }

    NSDictionary *entry = nil;
    PLSettings27SelectionKind kind = PLSettings27ReadSelectionFromState(&entry);
    UIViewController *pane = nil;
    if (kind == PLSettings27SelectionEntry && entry) {
        pane = PLRootListPaneForEntry(entry);
    } else if (kind == PLSettings27SelectionUnknown && moved.count) {
        pane = moved.firstObject;
    }

    if (moved) {
        PLSettings27RestoreDetailHost(secondary);
    }
    collapsePending = NO;

    if (!pane || [target.viewControllers containsObject:pane]) return;

    NSArray<UIViewController *> *stackToPush = (moved.firstObject == pane) ? moved : @[pane];
    if (target.viewControllers.count > 1) {
        PLSettings27NoteReplacedHost(target.viewControllers[1]);
    }
    fillingDetail = YES;
    @try {
        for (UIViewController *controller in stackToPush) {
            if ([controller respondsToSelector:@selector(setRootController:)])
                [controller performSelector:@selector(setRootController:) withObject:target];
        }
        NSArray<UIViewController *> *base =
            target.viewControllers.count ? @[target.viewControllers.firstObject] : @[];
        [target setViewControllers:[base arrayByAddingObjectsFromArray:stackToPush] animated:NO];
    } @catch (NSException *exception) {
        PLRootListNote([NSString stringWithFormat:@"[iOS27] collapse move raised %@: %@",
                                                  exception.name, exception.reason]);
    } @finally {
        fillingDetail = NO;
    }
}

BOOL PLSettings27ShouldBlockNavBarHide(UINavigationController *navigation, BOOL hidden) {
    if (!hidden || navigation != PLSettings27DetailColumn()) return NO;
    return PLRootListIsFilledContainer(navigation.topViewController);
}

void PLSettings27FillDetailColumn(void) {
    if (fillingDetail || !PLSettings27EnsureLayout()) return;

    UISplitViewController *split = PLSettings27SplitViewController();
    if (!split) return;

    BOOL collapsed = split.isCollapsed;
    static int lastCollapsed = -1;
    if (lastCollapsed != (int)collapsed) {
        int previous = lastCollapsed;
        lastCollapsed = (int)collapsed;
        PLRootListNote([NSString stringWithFormat:@"[iOS27] split view is %s",
                                                  collapsed ? "collapsed" : "expanded"]);
        if (collapsed && previous == 0) {
            collapsePending = YES;
            dispatch_async(dispatch_get_main_queue(), ^{
                PLSettings27FinishCollapse();
            });
            return;
        }
        collapsePending = NO;
        UINavigationController *secondary = PLSettings27SecondaryColumn(split);
        UIViewController *secRoot = secondary.viewControllers.firstObject;
        if (secRoot && !PLRootListIsFilledContainer(secRoot)) {
            [savedDetailHost release];
            savedDetailHost = nil;
            savedDetailNavBarHidden = NO;
        }
    }
    if (collapsed) {
        if (collapsePending) PLSettings27FinishCollapse();
        return;
    }

    UINavigationController *detail = PLSettings27SecondaryColumn(split);
    if (!detail) return;

    NSDictionary *entry = nil;
    PLSettings27SelectionKind kind = PLSettings27ReadSelectionFromState(&entry);
    if (kind == PLSettings27SelectionUnknown) {
        UIViewController *primary =
            [split viewControllerForColumn:UISplitViewControllerColumnPrimary];
        if ([primary isKindOfClass:UINavigationController.class]) {
            kind = PLSettings27ReadSelectionInView(
                ((UINavigationController *)primary).viewControllers.firstObject.viewIfLoaded,
                &entry);
        }
    }

    if (kind == PLSettings27SelectionSystem) {
        // On a cold URL launch, Settings still receives options.URLContexts and its own async
        // route fires multiple mutations (start + commit) falling back to an Apple section right
        // after our pane opens. Hold our pane through that brief startup bounce window.
        if (coldURLEntry && CACurrentMediaTime() < coldURLGraceUntil &&
            PLRootListIsFilledContainer(detail.viewControllers.firstObject)) {
            PLSettings27SetSelectionForEntry(coldURLEntry);
            return;
        }
        [coldURLEntry release];
        coldURLEntry = nil;
        coldURLGraceUntil = 0;

        PLSettings27RestoreDetailHost(detail);
        return;
    }

    if (kind != PLSettings27SelectionEntry || !entry) return;

    if (coldURLEntry && entry != coldURLEntry) {
        [coldURLEntry release];
        coldURLEntry = nil;
        coldURLGraceUntil = 0;
    }

    UIViewController *pane = PLRootListPaneForEntry(entry);
    if (!pane) return;

    BOOL alreadyRoot = (detail.viewControllers.firstObject == pane);
    PLSettings27PlacePaneInDetailColumn(detail, pane, NO);
    if (!alreadyRoot) {
        PLRootListNote([NSString stringWithFormat:@"[iOS27] filled detail column with %@",
                                                  entry[@"label"]]);
    }
}

UIViewController *PLSettings27PaneForPush(UINavigationController *navigation,
                                         UIViewController *replacedHost) {
    if (!layout.state || navigation.viewControllers.count != 1) return nil;
    if (PLRootListIsFilledContainer(navigation.viewControllers.firstObject)) return nil;
    if (navigation == PLSettings27DetailColumn()) return nil;
    NSDictionary *entry = nil;
    if (PLSettings27ReadSelectionInView(navigation.viewControllers.firstObject.view, &entry) !=
        PLSettings27SelectionEntry)
        return nil;
    UIViewController *pane = entry ? PLRootListPaneForEntry(entry) : nil;
    if (!pane || [navigation.viewControllers containsObject:pane]) return nil;

    // If a collapse is still pending (or the pane is still attached to the secondary column),
    // restore the secondary column before substituting so we never overwrite the real detail host.
    UISplitViewController *split = PLSettings27SplitViewController();
    UINavigationController *secondary = PLSettings27SecondaryColumn(split);
    if (secondary && secondary != navigation &&
        PLRootListIsFilledContainer(secondary.viewControllers.firstObject)) {
        PLSettings27RestoreDetailHost(secondary);
    }
    collapsePending = NO;
    PLSettings27NoteReplacedHost(replacedHost);
    return pane;
}

// --- opening an entry from a Settings URL ---------------------------------------------------------
//
// Before iOS 18, prefs:root=<entry>&path=<page>/<page> (also App-prefs:) opened an entry the way
// Settings opens its own panes: the root list found the entry by its identifier, pushed its
// controller, and handed the controller the URL's parameters through -handleURL:withCompletion:,
// which leads on to the pages named by path. Tweaks use it to bring the user back to their pane,
// after a respring for instance.
//
// Settings on iOS 27 routes a URL through its own route types (SettingsApp.SettingsURLRoute):
// URLs are rewritten to settings-navigation://<host>, and the host must name one of Settings' own
// sidebar items. LegacyPrefPaneURLRoute, the route that once served bundles, returns nothing. A URL
// naming one of our entries therefore ends at the root list. So such a URL is taken here instead:
// the stack is taken back to the root list, the entry's pane -- the same one a tap on its row
// shows -- is put on top of it, and the pane then receives the parameters as it did before.
//
// It happens at one of two moments, both events rather than waits: when the URL arrives, if
// Settings' navigation stack exists, or else when that stack first appears (a URL that launches
// Settings comes with the scene's connection, before there is any interface).

// The PSController methods a pane receives a URL's parameters through.
@protocol PLURLHandling
@optional
- (void)handleURL:(NSDictionary *)parameters;
- (void)handleURL:(NSDictionary *)parameters withCompletion:(void (^)(void))completion;
@end

static NSDictionary *pendingRecord;
static NSDictionary<NSString *, NSString *> *pendingParameters;

// The URL's parameters as Settings handed them to a pane: "root=General&path=About" gives root and
// path; a first component without "=" is the root (App-prefs:General). Nil for another scheme.
static NSDictionary<NSString *, NSString *> *PLSettings27URLParameters(NSURL *url) {
    NSString *scheme = url.scheme.lowercaseString;
    if (![scheme isEqualToString:@"prefs"] && ![scheme isEqualToString:@"app-prefs"]) return nil;
    NSMutableDictionary<NSString *, NSString *> *parameters = [NSMutableDictionary dictionary];
    for (NSString *component in [url.resourceSpecifier componentsSeparatedByString:@"&"]) {
        NSRange equals = [component rangeOfString:@"="];
        if (equals.location == NSNotFound) {
            if (component.length && !parameters[@"root"])
                parameters[@"root"] = component.stringByRemovingPercentEncoding ?: component;
            continue;
        }
        NSString *key = [component substringToIndex:equals.location];
        NSString *value = [component substringFromIndex:NSMaxRange(equals)];
        if (key.length) parameters[key] = value.stringByRemovingPercentEncoding ?: value;
    }
    return parameters[@"root"].length ? parameters : nil;
}

// The entry a URL names, by the entry's identifier as the specifier injection gave it (its label)
// or by the name of its plist.
static NSDictionary *PLSettings27EntryForURL(NSURL *url, NSDictionary<NSString *, NSString *> **parameters) {
    NSDictionary<NSString *, NSString *> *found = PLSettings27URLParameters(url);
    NSString *root = found[@"root"];
    if (!root) return nil;
    for (NSDictionary *entry in PLRootListPreferenceEntries()) {
        if ([entry[@"label"] isEqual:root] || [entry[@"name"] isEqual:root]) {
            if (parameters) *parameters = found;
            return entry;
        }
    }
    return nil;
}

BOOL PLSettings27TakeURL(NSURL *url, BOOL coldLaunch) {
    NSDictionary<NSString *, NSString *> *parameters = nil;
    NSDictionary *entry = PLSettings27EntryForURL(url, &parameters);
    if (!entry) return NO;
    PLRootListNote([NSString stringWithFormat:@"[url] %@ names %@", url, entry[@"label"]]);
    [pendingRecord release];
    pendingRecord = [entry retain];
    [pendingParameters release];
    pendingParameters = [parameters copy];
    pendingColdLaunch = coldLaunch;
    return YES;
}

// Settings' navigation stack, from the key window down.
UINavigationController *PLSettings27Navigation(void) {
    UINavigationController *detail = PLSettings27DetailColumn();
    if (detail) return detail;
    UISplitViewController *split = PLSettings27SplitViewController();
    if (split) {
        UIViewController *compact =
            [split viewControllerForColumn:UISplitViewControllerColumnCompact];
        if ([compact isKindOfClass:UINavigationController.class] && compact.viewIfLoaded.window)
            return (UINavigationController *)compact;
        UIViewController *primary =
            [split viewControllerForColumn:UISplitViewControllerColumnPrimary];
        if ([primary isKindOfClass:UINavigationController.class] && primary.viewIfLoaded.window)
            return (UINavigationController *)primary;
    }
    UIWindow *key = PLSettings27KeyWindow();
    for (UIViewController *controller = key.rootViewController; controller;
         controller = controller.childViewControllers.firstObject) {
        if ([controller isKindOfClass:UINavigationController.class]) return (UINavigationController *)controller;
    }
    return nil;
}

void PLSettings27OpenTakenURL(UINavigationController *navigation) {
    // Not yet on screen (a URL that launches Settings): kept for the stack's first appearance.
    if (!navigation.viewIfLoaded.window) return;
    NSDictionary *entry = [pendingRecord autorelease];
    NSDictionary<NSString *, NSString *> *parameters = [pendingParameters autorelease];
    BOOL coldLaunch = pendingColdLaunch;
    pendingRecord = nil;
    pendingParameters = nil;
    pendingColdLaunch = NO;
    if (!entry || !navigation) return;
    UIViewController *pane = PLRootListPaneForEntry(entry);
    if (!pane) return;

    UINavigationController *detail = PLSettings27DetailColumn();
    if (detail && navigation == detail) {
        if (coldLaunch) {
            [coldURLEntry release];
            coldURLEntry = [entry retain];
            coldURLGraceUntil = CACurrentMediaTime() + 1.0;
        } else {
            [coldURLEntry release];
            coldURLEntry = nil;
            coldURLGraceUntil = 0;
        }
        PLSettings27SetSelectionForEntry(entry);
        PLSettings27PlacePaneInDetailColumn(detail, pane, YES);
    } else {
        // Pushed from outside Settings' own navigation, a controller is wrapped as a foreign entry,
        // and a page pushed from inside such a wrapper lands on Settings' blank error page. Setting
        // the stack keeps the pane a plain member of it.
        if (navigation.viewControllers.count > 1) [navigation popToRootViewControllerAnimated:NO];
        if ([pane respondsToSelector:@selector(setRootController:)])
            [pane performSelector:@selector(setRootController:) withObject:navigation];
        [navigation setViewControllers:[navigation.viewControllers arrayByAddingObject:pane]
                              animated:NO];
    }
    PLRootListNote([NSString stringWithFormat:@"[url] opened %@ with %@", entry[@"label"], parameters]);
    if ([pane respondsToSelector:@selector(handleURL:withCompletion:)]) {
        [(id<PLURLHandling>)pane handleURL:parameters withCompletion:nil];
    } else if ([pane respondsToSelector:@selector(handleURL:)]) {
        [(id<PLURLHandling>)pane handleURL:parameters];
    }
}

BOOL PLSettings27HasTakenURL(void) {
    return pendingRecord != nil;
}

static NSMutableDictionary *PLPreparedIcons(void) {
    static NSMutableDictionary *icons;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        icons = [[NSMutableDictionary alloc] init];
    });
    return icons;
}

UIImage *PLPreparedRootListIcon(NSString *identifier) {
    NSMutableDictionary *icons = PLPreparedIcons();
    @synchronized(icons) {
        id image = icons[identifier];
        if (image) return image == NSNull.null ? nil : image;
    }
    // Rows can now be shown before the icons are prepared in the background: load this one here.
    for (NSDictionary *entry in PLRootListPreferenceEntries()) {
        if (![entry[@"identifier"] isEqual:identifier]) continue;
        UIImage *image = PLIconForEntry(entry);
        image = [image imageByPreparingForDisplay] ?: image;
        @synchronized(icons) {
            icons[identifier] = image ?: (id)NSNull.null;
        }
        return image;
    }
    return nil;
}

void PLPrepareRootListIcons(void (^completion)(void)) {
    NSArray<NSDictionary *> *entries = PLRootListPreferenceEntries();
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        for (NSDictionary *entry in entries) {
            @autoreleasepool {
                UIImage *image = PLIconForEntry(entry);
                image = [image imageByPreparingForDisplay] ?: image;
                NSMutableDictionary *icons = PLPreparedIcons();
                @synchronized(icons) {
                    icons[entry[@"identifier"]] = image ?: (id)NSNull.null;
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), completion);
    });
}

// Called from the constructor, before Settings builds its first snapshot. The layout is resolved
// on the first mutation, when SettingsApp's types are certain to be loaded.
void PLSettings27HookEarly(void) {
    hookedMutations = PLSettings27HookMutations();
}

void PLSettings27Start(void) {
    if (!PLSettings27EnsureLayout()) {
        return;
    }
    if (hookedMutations && PLSettings27SelectionLayoutReady()) {
        PLPrepareRootListIcons(^{});
        return;
    }
    PLPrepareRootListIcons(^{
        static CFRunLoopObserverRef observer;
        if (!observer) {
            observer = CFRunLoopObserverCreate(kCFAllocatorDefault,
                                               kCFRunLoopBeforeTimers | kCFRunLoopBeforeWaiting,
                                               true, -2000000, PLSettings27Inject, NULL);
            if (!observer) return;
            CFRunLoopAddObserver(CFRunLoopGetMain(), observer, kCFRunLoopCommonModes);
        }
    });
}
