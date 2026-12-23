# Java Design Patterns

A set of small, standalone Java examples demonstrating object-oriented design patterns. Each pattern lives in its own project directory and includes a `src` tree with a runnable `Main` or demo class. Most examples use the `com.example.pattern` package; the repository also contains two additional sample projects.

## Examples

| Directory | Pattern / example | What it demonstrates |
| --- | --- | --- |
| `BridgeDesignPatternExample/` | Bridge | Separates remote controls from devices such as TVs and radios. |
| `ChainOfResponsibilityDesignPattern/` | Chain of Responsibility | Passes a leave-approval request through a hierarchy of approvers. |
| `CommandDesignPatternExample/` | Command | Encapsulates light on/off requests as command objects invoked by a remote control. |
| `CompositeDesignPatternExample/` | Composite | Represents individual developers and managers through a common employee abstraction. |
| `DesignPatternSelectionProblem1/` | Adapter | Adapts A4 print requests to a printer that accepts only A3 and A5 media. |
| `FacadeDesignPatternExample/` | Facade | Simplifies home-theater controls behind a single facade. |
| `FactoryDesignPatternExample/` | Factory | Creates document exporters for formats such as PDF, HTML, and Word. |
| `FlyweightDesignPatternexample/` | Flyweight | Shares tree-type data to reduce repeated object state. |
| `IteratorDesignPatternExample/` | Iterator | Traverses a product catalog through an iterator. |
| `MementoDesignPatternExample/` | Memento | Saves and restores shopping-cart state. |
| `ProtoTypeDesignPatternExample/` | Prototype | Demonstrates cloning an employee object. The directory uses the spelling `ProtoType`. |
| `ProxyDesignPatternExample/` | Proxy | Places a proxy in front of a document implementation. |
| `StateDesignPatternExample/` | State | Models appointment transitions with separate state classes. |
| `StrategyDesignPatternExample/` | Strategy | Selects among UPI, debit-card, NEFT, and RTGS payment strategies. |
| `VisitorDesignPatternExample/` | Visitor | Applies examination-related operations to written and online exam types. |
| `Sample1/` | Builder-style sample | Contains a building construction API and a hamburger restaurant sample. |
| `Sample3/` | Adapter-style sample | Adapts a legacy XML processor to a document-reader interface. |

## Repository layout

```text
.
├── BridgeDesignPatternExample/
├── ChainOfResponsibilityDesignPattern/
├── CommandDesignPatternExample/
├── CompositeDesignPatternExample/
├── DesignPatternSelectionProblem1/
├── FacadeDesignPatternExample/
├── FactoryDesignPatternExample/
├── FlyweightDesignPatternexample/
├── IteratorDesignPatternExample/
├── MementoDesignPatternExample/
├── ProtoTypeDesignPatternExample/
├── ProxyDesignPatternExample/
├── Sample1/
├── Sample3/
├── StateDesignPatternExample/
├── StrategyDesignPatternExample/
└── VisitorDesignPatternExample/
```

The pattern projects are independent examples, not one combined application. Most contain Eclipse project metadata (`.project` and `.classpath`) and Java module descriptors (`src/module-info.java`). Maven `pom.xml` files are present in some projects, but there is no repository-wide Maven parent build.

## Getting started

1. Install a JDK compatible with the project configuration.
2. Open or import an individual example directory in an IDE such as Eclipse, using that directory as a standalone Java project.
3. Run its `Main` or demo class to see the example in action.

For projects with a `pom.xml`, run Maven from that project's directory:

```bash
mvn test
mvn package
```

For examples without a Maven descriptor, use the IDE's Java build/run support or compile the source in that project with a compatible JDK. The repository currently includes `bin/` output in some directories; prefer rebuilding from `src/` when working with an example.

## Tests

Some projects include a `test/` source tree, and the Bridge example has JUnit test classes. Check each project's build configuration and test dependencies before running its tests. There is no top-level test command that builds every example together.

## License

No repository-level license is currently specified.
