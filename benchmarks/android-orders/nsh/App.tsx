// NSH counterpart of demos/gui_bench/catalog/catalog.mbt for the narrow
// Android benchmark. Use the built-in indexed source and recycled cells.
import {computed, List, mount, signal, Text, View} from "nsh";
import type {ReadonlyListSource} from "nsh";

const paper = "#f3f2ed", ink = "#152d2a", muted = "#596967";
const accent = "#146253", line = "#c9d0ce";
const card = {backgroundColor: "#ffffff", borderRadius: 20};
const divider = {height: 1, marginHorizontal: 16, backgroundColor: line};
const label = {fontSize: 11, lineHeight: 16, fontWeight: 500, color: muted};
const metric = {fontSize: 16, lineHeight: 24, fontWeight: 600, color: ink};
const body = {fontSize: 16, lineHeight: 24, color: ink};
const value = {fontSize: 14, lineHeight: 20, color: muted};
const button = {marginHorizontal: 16, marginVertical: 8, height: 48, borderRadius: 24};

function amount(i: number) {
  const cents = ((i % 500000) * 7919) % 500000 + 1000;
  return "$" + Math.floor(cents / 100) + "." + String(cents % 100).padStart(2, "0");
}

function Orders() {
  const count = signal(1000000);
  const descending = signal(false);
  const selected = signal<number | null>(null);
  const orders = computed<ReadonlyListSource<number>>(() => {
    const length = count(), reverse = descending();
    return {length, at: i => reverse ? length - i - 1 : i};
  });
  const header = (
    <View style={{gap: 20}}>
      <Text style={{color: ink, fontSize: 34, lineHeight: 41, fontWeight: 500}}>Orders</Text>
      <View style={card}>
        <View class="flex-row" style={{padding: 16, gap: 12}}>
          <View class="flex-1 items-center">
            <Text style={label}>Orders</Text>
            <Text style={metric}>{count() === 10000 ? "10,000" : "1,000,000"}</Text>
          </View>
          <View class="flex-1 items-center">
            <Text style={label}>Selected</Text>
            <Text style={metric}>{selected() === null ? "None" : "#" + (selected()! + 1)}</Text>
          </View>
        </View>
        <View style={divider}/>
        <View role="button" testID="size" class="items-center justify-center active:opacity-70"
          style={{...button, borderColor: line, borderWidth: 1}}
          onPress={() => { selected.set(null); count.update(n => n === 10000 ? 1000000 : 10000); }}>
          <Text style={{fontSize: 14, fontWeight: 500, color: ink}}>
            {count() === 10000 ? "Show 1,000,000 orders" : "Show 10,000 orders"}
          </Text>
        </View>
      </View>
      <View style={card}>
        <View class="flex-row items-center justify-between" style={{paddingHorizontal: 16, height: 48}}>
          <Text style={body}>Order ID</Text>
          <Text style={value}>{descending() ? "Descending" : "Ascending"}</Text>
        </View>
        <View style={divider}/>
        <View role="button" testID="reverse" class="flex-row items-center justify-center active:opacity-70"
          style={{...button, backgroundColor: accent, gap: 6}} onPress={() => descending.update(v => !v)}>
          <Text style={{color: "#ffffff", fontSize: 18}}>↻</Text>
          <Text style={{color: "#ffffff", fontSize: 14, fontWeight: 500}}>Reverse order</Text>
        </View>
      </View>
    </View>
  );
  return (
    <View class="flex-1 pt-[env(safe-area-inset-top)] pb-[env(safe-area-inset-bottom)]" style={{backgroundColor: paper}}>
      <List class="flex-1" each={orders()} header={header} estimatedItemSize={52}
        contentStyle={{padding: 16, gap: 20}} keyExtractor={id => "order-" + id}>
        {(id) => (
          <View role="button" class="flex-row items-center active:opacity-70"
            style={{...card, paddingHorizontal: 16, minHeight: 52, gap: 12}}
            testID={"order-" + id()} onPress={() => selected.set(id())}>
            <Text class="flex-1" style={body}>{"Order #" + (id() + 1)}</Text>
            <Text style={value}>{amount(id())}</Text>
            {selected() === id() ? <Text style={{color: accent}}>✓</Text> : null}
          </View>
        )}
      </List>
    </View>
  );
}

mount(Orders);
