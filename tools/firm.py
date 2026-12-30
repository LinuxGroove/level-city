"""Level Best's firm: the machines that wreck buildings by themselves, the plans
that are bought once and change how something works, and how the balance
script's bot runs them. The numbers here are exported with the rest.
"""

# A machine works through the city by itself, a building at a time: the oldest
# district first, never the building you're in. `work` is how much of the
# city's worth one of them gets through in a second, before what your upgrades
# and plans add and against how tough the city is. Each one costs GROWTH times
# the last, and every MARK of a kind doubles all of that kind: that's what makes
# the rate climb by shares and not by steps.
MACHINE_MOST = 100
GROWTH = 1.28
MARK = 10
MARK_GIVES = 2.0
# name, first price, work, district it starts in, the plan that brings it, in words
MACHINES = [
    ("Labourer", 240, 0.4, 0, None, "A hammer, a barrow and all day"),
    ("Mini digger", 2_400, 1.8, 0, "Digger hire", "Goes in through the front door"),
    ("Skid steer", 40_000, 8, 1, "Skid steers", "Small, quick and not at all careful"),
    ("Bulldozer", 420_000, 26, 2, "Dozer yard", "Pushes till there's nothing to push"),
    ("High-reach rig", 5_000_000, 100, 3, "High-reach rigs", "Eats a building from the roof down"),
    ("Crane and ball", 40_000_000, 420, 4, "Crane hire", "One swing, one wall"),
    ("Blasting team", 150_000_000, 1_300, 4, "Blasting licence", "They count to three, and mean it"),
    ("Tower eater", 600_000_000, 4_200, 5, "Tower eaters", "Sits on a skyscraper and comes down with it"),
]

# A plan is bought once in each city. Some give a boost, some put something new
# on sale (the machines and upgrades that name them), and most lead to another.
# name, what it's about, district, price, the plan before it, what it gives, in words
PLANS = [
    ("Proper boots", "You", 0, 60, None, {"pace": 0.10}, "10% quicker on your feet"),
    ("Wider swing", "You", 0, 160, None, {"hits": 1}, "Every swing hits one more thing"),
    ("Back into it", "You", 0, 350, "Wider swing", {"heavy": 0.40}, "Heavy swings do 40% more damage"),
    ("Throwing arm", "You", 0, 600, "Proper boots", {"throw": 0.60}, "What you throw does 60% more damage"),
    ("Digger hire", "Machines", 0, 1_200, None, {}, "Puts the mini digger on sale"),
    ("Sorted skips", "Money", 0, 2_600, None, {"pay": 0.10}, "10% more money for everything"),
    ("Loose joints", "You", 0, 4_500, "Back into it", {}, "A new upgrade: Aftershock"),
    ("Longer handles", "You", 0, 8_000, "Wider swing", {"reach": 0.20}, "You reach 20% further"),
    ("Site office", "Machines", 0, 14_000, "Digger hire", {}, "A new upgrade: Foremen"),
    ("Skid steers", "Machines", 1, 50_000, "Digger hire", {}, "Puts the skid steer on sale"),
    ("Trade account", "Money", 1, 70_000, "Sorted skips", {"machine_price": -0.12}, "Machines cost 12% less"),
    ("Floodlit shifts", "Machines", 1, 120_000, "Site office", {"night": 0.25}, "Machines work at a quarter speed while you're away"),
    ("Party walls", "Buildings", 1, 160_000, "Loose joints", {}, "A new upgrade: Dominoes"),
    ("Tap and listen", "You", 1, 220_000, "Longer handles", {"clean": 0.03}, "+3% chance of a clean break"),
    ("Dozer yard", "Machines", 2, 480_000, "Skid steers", {}, "Puts the bulldozer on sale"),
    ("Bigger satchels", "You", 2, 650_000, None, {"bag": 0.50, "reload": 0.30}, "Half as many charges again, and 30% quicker reloads"),
    ("Short fuse", "Buildings", 2, 900_000, None, {"fall_time": -2.0}, "Buildings creak for 2 seconds less before they go"),
    ("Neat work", "Buildings", 2, 1_400_000, "Short fuse", {"tidy": 0.25}, "A building that falls straight down pays 25% more again"),
    ("Scrap dealer", "Money", 2, 2_200_000, "Trade account", {"haul": 0.15}, "What machines wreck pays 15% more of its worth"),
    ("High-reach rigs", "Machines", 3, 5_500_000, "Dozer yard", {}, "Puts the high-reach rig on sale"),
    ("Weak points", "Buildings", 3, 8_000_000, "Party walls", {"supports": -0.12}, "Buildings fall with 12% fewer of their walls gone"),
    ("Dot's black book", "Money", 3, 11_000_000, "Scrap dealer", {"job_bonus": 0.50}, "Rush jobs pay twice the bonus"),
    ("Second gear", "Machines", 3, 16_000_000, "High-reach rigs", {"plant": 0.50}, "Every machine is 50% faster"),
    ("Second shift", "Machines", 3, 22_000_000, "Floodlit shifts", {"night": 0.25}, "Machines work at half speed while you're away"),
    ("Crane hire", "Machines", 4, 45_000_000, "High-reach rigs", {}, "Puts the crane and ball on sale"),
    ("In the rhythm", "You", 4, 80_000_000, "Tap and listen", {"chain_max": 0.50}, "The chain goes up to 0.5 higher"),
    ("Blasting licence", "Machines", 4, 130_000_000, "Crane hire", {}, "Puts the blasting team on sale"),
    ("Clean brick", "Money", 4, 170_000_000, "Sorted skips", {"pay": 0.25}, "25% more money for everything"),
    ("Shockwaves", "Buildings", 4, 240_000_000, "Weak points", {"domino": 0.10}, "+10% chance a falling building takes next door with it"),
    ("Tower eaters", "Machines", 5, 500_000_000, "Blasting licence", {}, "Puts the tower eater on sale"),
    ("Never off", "Machines", 5, 700_000_000, "Second shift", {"night": 0.50}, "Machines work at full speed while you're away"),
    ("Everything at once", "Machines", 5, 1_000_000_000, "Second gear", {"plant": 1.00}, "Every machine is twice as fast"),
    ("Last push", "You", 5, 1_500_000_000, "In the rhythm", {"damage": 0.50, "speed": 0.20}, "50% more damage and 20% more swings"),
]
ROW = {p[0]: p for p in PLANS}


def work(owned, up, tough=1.0):
    """How much of the city's worth so many of each machine get through in a second."""
    return sum(n * m[2] * MARK_GIVES ** (n // MARK) for m, n in zip(MACHINES, owned)) * up["plant"] / tough


class Firm:
    """The part of the bot that runs the firm. Bot has the rest."""

    def start_firm(self):
        self.plant = [0] * len(MACHINES)
        self.plans = []
        self.worked_to = 0.0
        self.work_done = 0.0
        self.falls = 0.0
        self.wrecked = 0

    def work_rate(self, plant=None, up=None):
        return work(plant or self.plant, up or self.boost(self.lv), self.tough)

    def machine_price(self, k):
        return self.cost(MACHINES[k][1] * GROWTH ** self.plant[k]) * self.boost(self.lv)["machine_price"]

    def takings(self, lv=None):
        """Money a second from the machines."""
        up = self.boost(lv or self.lv)
        return self.work_rate(up=up) * up["haul"] * self.pay(lv or self.lv) / self.chainless()

    def firm_choices(self):
        """What the firm could buy: (price, money a second more, kind, which)."""
        out = []
        up = self.boost(self.lv)
        rate = up["haul"] * self.pay(self.lv) / self.chainless()
        now = self.work_rate(up=up)
        for k, m in enumerate(MACHINES):
            if m[3] <= self.district and (m[4] is None or m[4] in self.plans) and self.plant[k] < MACHINE_MOST:
                more = list(self.plant)
                more[k] += 1
                gain = self.work_rate(more, up) - now
                # The mark ahead is worth something before it's reached.
                gain = max(gain, (self.work_rate([n + (MARK - n % MARK if i == k else 0) for i, n in enumerate(self.plant)], up) - now) / (MARK * 1.6))
                out.append((self.machine_price(k), gain * rate, "machine", k))
        was = None
        for p in PLANS:
            if p[0] in self.plans or p[2] > self.district or p[4] and p[4] not in self.plans:
                continue
            if was is None:
                was = self.income() + self.takings()
            self.plans.append(p[0])
            gain = self.income() + self.takings() - was
            self.plans.pop()
            # What the bot can't feel is worth a little; what opens something, more.
            out.append((self.cost(p[3]) * up["plan_price"], max(gain, was * (0.03 if p[5] else 0.15)), "plan", p[0]))
        return out

    def run_firm(self):
        """The machines catch up with the clock."""
        secs, self.worked_to = self.t - self.worked_to, self.t
        self.work_done += secs * self.work_rate()
        while self.work_done > 0:
            lot = next((o for o in self.lots if o[0][5] <= self.district and o is not self.here), None)
            if lot is None:
                self.work_done = 0.0
                return
            worth = self.lot_worth(lot)
            if self.work_done < worth:
                return
            self.work_done -= worth
            self.wrecked += 1
            self.count("wrecked")
            self.flatten(lot, self.boost(self.lv)["haul"])

    def domino(self, d):
        """A building's just come down in district d: does next door go too?"""
        self.falls += self.boost(self.lv)["domino"]
        while self.falls >= 1.0:
            self.falls += self.boost(self.lv)["domino"] - 1.0
            lot = next((o for o in self.lots if o[0][5] == d), None)
            if lot is None:
                return
            self.count("dominoes")
            self.flatten(lot, 1.0, self.boost(self.lv)["keep"])
