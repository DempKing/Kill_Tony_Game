/** Things that happen between Mondays. */
export interface Outcome {
  text: string;
  cash?: number;
  nerve?: number;
  /** Heat waiting for you at the next show. */
  buzz?: number;
  gear?: boolean;
  joke?: boolean;
  sharpen?: number;
}

export interface StoryEvent {
  id: string;
  title: string;
  text: string;
  choices: [string, Outcome][];
}

export const STORIES: StoryEvent[] = [
  { id: 'open_grill', title: 'The taco truck is unattended', text: "The window's open, the grill's on, and there's a line of nine people looking at you.",
    choices: [['Start cooking', { text: 'You sold eleven tacos and one apron. The owner came back and split it with you.', cash: 70 }],
      ['Work the line', { text: 'You do ten minutes for hungry people. Hardest room in Texas.', buzz: 8, sharpen: 1 }]] },
  { id: 'wrong_wedding', title: 'Wrong wedding', text: "You followed the smell of brisket into a reception. Someone hands you a mic and says, 'You're the cousin, right?'",
    choices: [["I'm the cousin", { text: 'You give a toast. People weep. An uncle slips you eighty bucks.', cash: 80 }],
      ['Confess everything', { text: 'They let you stay. The groom tells you a story you will absolutely be using.', joke: true }]] },
  { id: 'viral_dog', title: 'A dog steals your notebook', text: 'A corgi has your notebook and a head start.',
    choices: [['Chase the corgi', { text: 'You get it back, chewed. The bad pages were the ones it ate.', sharpen: 2 }],
      ['Let him have it', { text: "The owner's mortified and gives you her jacket pocket's worth of cash.", cash: 50, nerve: 1 }]] },
  { id: 'old_comic', title: 'The old comic at the bar', text: 'He opened for everybody you like. He says he will watch your minute or he will buy you a drink.',
    choices: [['Watch my minute', { text: "\"Cut the first line. All of them. Every joke.\" He's right about every joke.", sharpen: 2 }],
      ['Take the drink', { text: 'Four stories and one hug. You walk home a foot taller.', nerve: 2 }]] },
  { id: 'elevator', title: 'Stuck in an elevator', text: 'Forty minutes with five strangers, one of whom is breathing very loudly.',
    choices: [['Do your set', { text: 'Captive audience. One guy asks for the emergency phone. To book you.', buzz: 6, cash: 30 }],
      ['Listen to them', { text: 'The loud breather has had an incredible life. You take notes.', joke: true }]] },
  { id: 'estate_sale', title: 'Estate sale', text: 'A dead magician\'s house. Everything must go, including something in the basement that moved.',
    choices: [['Check the basement', { text: 'It was a rabbit. It was also sitting on something useful.', gear: true }],
      ['Work the front table', { text: 'You sell a stranger his own hat. Commission.', cash: 60 }]] },
  { id: 'parking', title: 'The tow truck', text: "Your friend's car is on the hook. The driver says he'll drop it for a good joke.",
    choices: [['Tell your best one', { text: 'He laughs so hard he forgets the fee. Then he tells the whole yard about you.', buzz: 10 }],
      ['Bribe him', { text: 'He takes your money AND the car. Your friend owes you a very large favor.', nerve: 1, sharpen: 1 }]] },
  { id: 'heckler_bus', title: 'Heckled on the bus', text: "A kid, maybe seven: 'You look like you talk to pigeons.'",
    choices: [['Go back at him', { text: 'You lose. Badly. But you leave with three new comebacks, all his.', sharpen: 1, buzz: 4 }],
      ['Write it down', { text: 'He signs a release. His mom negotiates the back end.', joke: true }]] },
  { id: 'corporate', title: 'Corporate lunch gig', text: 'A software company wants "something clean, about synergy," at 11:45 a.m. in a hallway.',
    choices: [['Do the hallway', { text: 'You did synergy. The check cleared. Tell no one.', cash: 110, nerve: -1 }],
      ['Turn it down', { text: "Somebody at the club heard you said no. That's worth something here.", buzz: 8 }]] },
  { id: 'lake', title: 'Lake day', text: 'Friends with a boat. You remember those? You have one afternoon.',
    choices: [['Get on the boat', { text: 'You do not think about comedy for six hours. It is like sleep.', nerve: 2 }],
      ['Write on the dock', { text: 'The boat leaves without you. The joke is about the boat.', joke: true }]] },
];

export const DAY_JOBS: [string, string, number][] = [
  ['Brunch shift', 'You carried 212 mimosas. None of them were for you.', 70],
  ['Working the door', "You checked IDs for six hours. Everyone's Gemini.", 65],
  ['Bike deliveries', 'Nine drop-offs, one goose. You do not want to talk about the goose.', 60],
  ['Moving a piano', 'It was the third floor. It is always the third floor.', 85],
  ['Scooter roundup', 'You rescued fourteen scooters from Lady Bird Lake. Twelve made it.', 60],
  ['Kids\' party', 'You were a pirate. A child said you had "no plunder in your eyes."', 75],
];
